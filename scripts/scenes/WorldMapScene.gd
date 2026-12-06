extends Control
## Refined, scannable World Map & Character Hub — zero walls of text!
## Features visual HC/XP/Stat pills, Neil EXP bar, STR/AGI/INT/VIT allocator,
## F..SSS mission grade stamps, and tabbed Character vs Materials left panel.

signal launch_mission(mission_id: String, is_raid: bool)
signal open_base_builder
signal back_to_title

var selected_layer: int = 1
var left_tab: String = "stats"  # stats, mats
var backdrop: AnimatedBackdrop
var mission_list_box: VBoxContainer

var hc_pill_lbl: Label
var lv_pill_lbl: Label
var clear_pill_lbl: Label
var pts_badge: PanelContainer
var pts_badge_lbl: Label
var left_level_lbl: Label
var left_xp_lbl: Label
var left_xp_bar: ProgressBar

var left_content_box: VBoxContainer
var tab_stats_btn: Button
var tab_mats_btn: Button
var layer1_btn: Button
var layer2_btn: Button
var base_btn: Button
var raid_btn: Button
var socia_badge: PanelContainer
var atlas_modal: PanelContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	selected_layer = 2 if GameState.layer2_unlocked else 1
	AudioManager.play_music("base_sanctuary" if GameState.layer2_unlocked else "title_abyss")
	_build_ui()
	_refresh()


func _build_ui() -> void:
	backdrop = AnimatedBackdrop.new()
	backdrop.mode = "layer1"
	backdrop.z_index = -5
	add_child(backdrop)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.05, 0.02, 0.06, 0.74)
	add_child(shade)

	var main_vbox := VBoxContainer.new()
	main_vbox.anchor_left = 0.02
	main_vbox.anchor_right = 0.98
	main_vbox.anchor_top = 0.02
	main_vbox.anchor_bottom = 0.98
	main_vbox.add_theme_constant_override("separation", 10)
	add_child(main_vbox)

	# ---------------- COMPACT VISUAL TOP HEADER ----------------
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.96), HellTheme.COL_CRIMSON, 2, 10, 14, 8))
	main_vbox.add_child(header)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	header.add_child(hrow)

	var title := HellTheme.make_label("HELLISH AMBITIONS", 22, HellTheme.COL_CRIMSON_BRIGHT)
	hrow.add_child(title)

	var hc_pill := HellTheme.make_icon_pill(HellTheme.ICON_HC, "0", HellTheme.COL_GOLD, 15)
	hc_pill_lbl = hc_pill.find_child("ValueLabel", true, false)
	TooltipManager.bind_currency(hc_pill, "hc")
	hrow.add_child(hc_pill)

	var lv_pill := HellTheme.make_icon_pill(HellTheme.ICON_XP, "Lv.1", HellTheme.COL_XP_CYAN, 15)
	lv_pill_lbl = lv_pill.find_child("ValueLabel", true, false)
	TooltipManager.bind_currency(lv_pill, "xp")
	hrow.add_child(lv_pill)

	var clr_pill := HellTheme.make_icon_pill(HellTheme.ICON_BOSS, "0/54", HellTheme.COL_TEXT, 14)
	clear_pill_lbl = clr_pill.find_child("ValueLabel", true, false)
	TooltipManager.bind(clr_pill, "Mission Progress", "Campaign", "Total missions cleared across Layer 1 (25), Layer 2 (25), and Specialist Sidequests (4).", HellTheme.ICON_BOSS, HellTheme.COL_CRIMSON_BRIGHT)
	hrow.add_child(clr_pill)

	pts_badge = HellTheme.make_icon_pill(HellTheme.ICON_STR, "+0 PTS", HellTheme.COL_EMBER, 14)
	pts_badge_lbl = pts_badge.find_child("ValueLabel", true, false)
	TooltipManager.bind_currency(pts_badge, "pts")
	hrow.add_child(pts_badge)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(spacer)

	var atlas_btn := Button.new()
	atlas_btn.text = "Rift Atlas"
	HellTheme.style_button(atlas_btn, HellTheme.COL_ARCANE, Color(0.14, 0.07, 0.18))
	atlas_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		atlas_modal.visible = not atlas_modal.visible
	)
	hrow.add_child(atlas_btn)

	base_btn = Button.new()
	base_btn.text = "Sanctuary Base"
	HellTheme.style_button(base_btn, HellTheme.COL_EMBER, Color(0.22, 0.10, 0.08))
	base_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		open_base_builder.emit()
	)
	hrow.add_child(base_btn)

	var title_btn := Button.new()
	title_btn.text = "Title"
	HellTheme.style_button(title_btn, HellTheme.COL_IRON)
	title_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		back_to_title.emit()
	)
	hrow.add_child(title_btn)

	# ---------------- BODY COLUMNS ----------------
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	main_vbox.add_child(body)

	# LEFT COLUMN: Clean Tabbed Character Sheet & Materials
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(405, 0)
	left_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.94), HellTheme.COL_CRIMSON, 2, 10, 12, 10))
	body.add_child(left_panel)

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(lvbox)

	# Portraits strip
	var portraits := HBoxContainer.new()
	portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	portraits.add_theme_constant_override("separation", 12)
	lvbox.add_child(portraits)
	portraits.add_child(_make_portrait_card("NEIL", "res://assets/art/portraits/neil_portrait.png", HellTheme.COL_EMBER))
	socia_badge = _make_portrait_card("SOCIA", "res://assets/art/portraits/socia_portrait.png", HellTheme.COL_GOLD)
	portraits.add_child(socia_badge)

	# Prominent Neil Level + EXP Banner on the left-hand side!
	var lvl_card := PanelContainer.new()
	lvl_card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.12, 0.06, 0.11, 0.96), HellTheme.COL_XP_CYAN, 2, 8, 10, 6))
	TooltipManager.bind_currency(lvl_card, "xp")
	lvbox.add_child(lvl_card)

	var lvl_vb := VBoxContainer.new()
	lvl_vb.add_theme_constant_override("separation", 4)
	lvl_card.add_child(lvl_vb)

	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 8)
	lvl_vb.add_child(lvl_row)
	lvl_row.add_child(HellTheme.make_icon_rect(HellTheme.ICON_XP, 22))
	left_level_lbl = HellTheme.make_label("NEIL  •  LEVEL 1", 16, HellTheme.COL_GOLD)
	left_level_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lvl_row.add_child(left_level_lbl)
	left_xp_lbl = HellTheme.make_label("0 / 100 XP", 12, HellTheme.COL_XP_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	lvl_row.add_child(left_xp_lbl)

	left_xp_bar = ProgressBar.new()
	left_xp_bar.custom_minimum_size = Vector2(0, 12)
	left_xp_bar.show_percentage = false
	HellTheme.style_progress_bar(left_xp_bar, HellTheme.COL_XP_CYAN)
	lvl_vb.add_child(left_xp_bar)

	# Clean Left Sub-tabs (Character Stats vs Materials Bag)
	var sub_tabs := HBoxContainer.new()
	sub_tabs.add_theme_constant_override("separation", 8)
	lvbox.add_child(sub_tabs)

	tab_stats_btn = Button.new()
	tab_stats_btn.text = "Stats & Gear"
	tab_stats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_stats_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		left_tab = "stats"
		_refresh()
	)
	sub_tabs.add_child(tab_stats_btn)

	tab_mats_btn = Button.new()
	tab_mats_btn.text = "Materials Bag"
	tab_mats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_mats_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		left_tab = "mats"
		_refresh()
	)
	sub_tabs.add_child(tab_mats_btn)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvbox.add_child(left_scroll)

	left_content_box = VBoxContainer.new()
	left_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_content_box.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left_content_box)

	# Raid alert button
	raid_btn = Button.new()
	raid_btn.text = "REPEL BASE RAID!"
	raid_btn.custom_minimum_size = Vector2(0, 42)
	HellTheme.style_button(raid_btn, HellTheme.COL_CRIMSON_BRIGHT, Color(0.32, 0.06, 0.09))
	raid_btn.pressed.connect(func():
		AudioManager.play_sfx("raid_horn", 0.02)
		launch_mission.emit("raid", true)
	)
	lvbox.add_child(raid_btn)

	# RIGHT COLUMN: Layer Tabs + Scannable Mission Cards
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.94), HellTheme.COL_CRIMSON, 2, 10, 12, 10))
	body.add_child(right_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 8)
	right_panel.add_child(rvbox)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	rvbox.add_child(tab_row)

	layer1_btn = Button.new()
	layer1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer1_btn.custom_minimum_size = Vector2(0, 42)
	layer1_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		selected_layer = 1
		_refresh()
	)
	tab_row.add_child(layer1_btn)

	layer2_btn = Button.new()
	layer2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer2_btn.custom_minimum_size = Vector2(0, 42)
	layer2_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		selected_layer = 2
		_refresh()
	)
	tab_row.add_child(layer2_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvbox.add_child(scroll)

	mission_list_box = VBoxContainer.new()
	mission_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_list_box.add_theme_constant_override("separation", 7)
	scroll.add_child(mission_list_box)

	_build_atlas_modal()


func _make_portrait_card(name_txt: String, tex_path: String, accent: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.06, 0.03, 0.06), accent, 2, 8, 5, 5))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	pc.add_child(vb)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(92, 92)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(tex_path):
		tr.texture = load(tex_path)
	vb.add_child(tr)
	vb.add_child(HellTheme.make_label(name_txt, 13, accent, HORIZONTAL_ALIGNMENT_CENTER))
	return pc


func _build_atlas_modal() -> void:
	atlas_modal = PanelContainer.new()
	atlas_modal.anchor_left = 0.22
	atlas_modal.anchor_right = 0.78
	atlas_modal.anchor_top = 0.16
	atlas_modal.anchor_bottom = 0.84
	atlas_modal.visible = false
	atlas_modal.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.08, 0.04, 0.09, 0.98), HellTheme.COL_ARCANE, 3, 14, 20, 16))
	add_child(atlas_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	atlas_modal.add_child(vb)

	vb.add_child(HellTheme.make_label("HELL RIFT ATLAS", 22, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	for node in GameData.HELL_ATLAS_NODES:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.14), HellTheme.COL_IRON, 1, 8, 12, 8))
		var cv := VBoxContainer.new()
		card.add_child(cv)
		cv.add_child(HellTheme.make_label("%s   [%s]" % [node["name"], node["status"]], 15, HellTheme.COL_EMBER))
		cv.add_child(HellTheme.make_label("Links: " + ", ".join(node["links"]), 13, HellTheme.COL_TEXT_DIM))
		vb.add_child(card)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(160, 40)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	HellTheme.style_button(close_btn, HellTheme.COL_CRIMSON)
	close_btn.pressed.connect(func(): atlas_modal.visible = false)
	vb.add_child(close_btn)


func _refresh() -> void:
	if backdrop != null:
		backdrop.configure("layer1" if selected_layer == 1 else "layer2")

	hc_pill_lbl.text = str(GameState.hc)
	lv_pill_lbl.text = "Lv.%d" % GameState.level
	clear_pill_lbl.text = "%d / %d" % [GameState.completed_missions.size(), GameData.missions.size()]
	pts_badge.visible = GameState.unspent_stat_points > 0
	pts_badge_lbl.text = "+%d STAT PTS!" % GameState.unspent_stat_points

	# Prominent Left-Hand Level & EXP Update
	left_level_lbl.text = "NEIL  •  LEVEL %d" % GameState.level
	left_xp_lbl.text = "%d / %d XP" % [GameState.xp, GameState.xp_for_next_level()]
	left_xp_bar.max_value = GameState.xp_for_next_level()
	left_xp_bar.value = GameState.xp

	HellTheme.style_button(tab_stats_btn, HellTheme.COL_GOLD if left_tab == "stats" else HellTheme.COL_IRON, Color(0.22, 0.09, 0.11) if left_tab == "stats" else Color(0.11, 0.06, 0.09))
	HellTheme.style_button(tab_mats_btn, HellTheme.COL_GOLD if left_tab == "mats" else HellTheme.COL_IRON, Color(0.22, 0.09, 0.11) if left_tab == "mats" else Color(0.11, 0.06, 0.09))

	HellTheme.style_button(layer1_btn, HellTheme.COL_GOLD if selected_layer == 1 else HellTheme.COL_IRON, Color(0.24, 0.09, 0.11) if selected_layer == 1 else Color(0.12, 0.07, 0.10))
	HellTheme.style_button(layer2_btn, HellTheme.COL_GOLD if selected_layer == 2 else HellTheme.COL_IRON, Color(0.24, 0.09, 0.11) if selected_layer == 2 else Color(0.12, 0.07, 0.10))
	layer1_btn.text = "Layer 1: 90s Ruins (25)"
	layer2_btn.disabled = not GameState.layer2_unlocked
	layer2_btn.text = "Layer 2: Gothic Ruins (29)" if GameState.layer2_unlocked else "Layer 2 (Clear 1-25)"

	base_btn.visible = GameState.layer2_unlocked
	socia_badge.visible = GameState.socia_joined
	raid_btn.visible = GameState.layer2_unlocked and GameState.raid_threat >= 50
	raid_btn.text = "BASE RAID READY! (100%)" if GameState.raid_threat >= 100 else "Intercept Raiders (%d%%)" % GameState.raid_threat

	_refresh_left_panel()
	_refresh_missions()


func _refresh_left_panel() -> void:
	for c in left_content_box.get_children():
		c.queue_free()

	if left_tab == "mats":
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		left_content_box.add_child(grid)
		var any := false
		for mat_id in GameData.MATERIALS.keys():
			var cnt := GameState.get_material_count(mat_id)
			if cnt > 0:
				any = true
				var m: Dictionary = GameData.MATERIALS[mat_id]
				var chip := HellTheme.make_material_chip(str(m.get("icon", "")), str(m["name"]), "x%d" % cnt, HellTheme.COL_TOXIC)
				chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				TooltipManager.bind_material(chip, mat_id)
				grid.add_child(chip)
		if not any:
			left_content_box.add_child(HellTheme.make_label("No materials yet.\nDefeat monsters to scavenge loot!", 14, HellTheme.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER))
		return

	# TAB 1: 4 Allocatable Core Stats + 8 Derived Combat Chips (incl. Crit Chance & Crit Mult) + Gear
	var stat_defs := [
		["str", "STR", GameState.stat_str, "Attack Power", HellTheme.ICON_STR, HellTheme.COL_CRIMSON_BRIGHT],
		["agi", "AGI", GameState.stat_agi, "Dodge & Crit", HellTheme.ICON_AGI, HellTheme.COL_GOLD],
		["int", "INT", GameState.stat_int, "Magic Atk/Def", HellTheme.ICON_INT, HellTheme.COL_ARCANE],
		["vit", "VIT", GameState.stat_vit, "Max HP & Def", HellTheme.ICON_VIT, HellTheme.COL_HP_GREEN]
	]
	var s_grid := GridContainer.new()
	s_grid.columns = 2
	s_grid.add_theme_constant_override("h_separation", 6)
	s_grid.add_theme_constant_override("v_separation", 6)
	left_content_box.add_child(s_grid)

	for sd in stat_defs:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.12), sd[5] if GameState.unspent_stat_points > 0 else HellTheme.COL_IRON, 1, 7, 7, 5))
		TooltipManager.bind_stat(card, sd[0])
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		card.add_child(hb)
		hb.add_child(HellTheme.make_icon_rect(sd[4], 24))
		var iv := VBoxContainer.new()
		iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(iv)
		iv.add_child(HellTheme.make_label("%s %d" % [sd[1], int(sd[2])], 14, sd[5]))
		iv.add_child(HellTheme.make_label(sd[3], 11, HellTheme.COL_TEXT_DIM))
		if GameState.unspent_stat_points > 0:
			var plus := Button.new()
			plus.text = "+"
			plus.custom_minimum_size = Vector2(30, 28)
			HellTheme.style_button(plus, sd[5])
			var sk: String = sd[0]
			plus.pressed.connect(func():
				if GameState.allocate_stat(sk):
					_refresh()
			)
			hb.add_child(plus)
		s_grid.add_child(card)

	# Derived Combat Chips (2x4 symmetrical grid — instant glanceability + hover tooltips!)
	var d_grid := GridContainer.new()
	d_grid.columns = 2
	d_grid.add_theme_constant_override("h_separation", 6)
	d_grid.add_theme_constant_override("v_separation", 6)
	left_content_box.add_child(d_grid)

	var derived := [
		["max_hp", "MAX HP", str(GameState.get_max_hp()), HellTheme.COL_HP_GREEN],
		["atk", "ATTACK", str(GameState.get_attack()), HellTheme.COL_EMBER],
		["def", "DEFENSE", str(GameState.get_defense()), HellTheme.COL_TEXT],
		["dodge", "DODGE", "%d%%" % int(round(GameState.get_dodge_chance() * 100.0)), HellTheme.COL_XP_CYAN],
		["crit_chance", "CRIT CHANCE", "%d%%" % int(round(GameState.get_crit_chance() * 100.0)), HellTheme.COL_GOLD],
		["crit_mult", "CRIT MULT", "%d%%" % int(round(GameState.get_crit_multiplier() * 100.0)), HellTheme.COL_EMBER],
		["m_atk", "MAGIC ATK", str(GameState.get_magic_attack()), HellTheme.COL_ARCANE],
		["m_def", "MAGIC DEF", str(GameState.get_magic_defense()), HellTheme.COL_ARCANE]
	]
	for dv in derived:
		var chip := HellTheme.make_stat_chip(dv[1], dv[2], dv[3])
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TooltipManager.bind_stat(chip, dv[0])
		d_grid.add_child(chip)

	# Equipped Loadout strip with item tooltips
	var w := GameData.get_weapon(GameState.equipped_weapon)
	var a := GameData.get_armor(GameState.equipped_armor)
	var eq_row := HBoxContainer.new()
	eq_row.add_theme_constant_override("separation", 6)
	left_content_box.add_child(eq_row)
	var wc := HellTheme.make_stat_chip("WEAPON", w["name"], HellTheme.COL_EMBER)
	wc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TooltipManager.bind_weapon(wc, w)
	var ac := HellTheme.make_stat_chip("ARMOR", a["name"], HellTheme.COL_GOLD)
	ac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TooltipManager.bind_armor(ac, a)
	eq_row.add_child(wc)
	eq_row.add_child(ac)


func _refresh_missions() -> void:
	for child in mission_list_box.get_children():
		child.queue_free()

	var list := GameData.get_missions_for_layer(selected_layer)
	for m in list:
		var mid: String = m["id"]
		var unlocked := GameState.is_mission_unlocked(mid)
		var cleared := GameState.is_mission_completed(mid)
		var grade := GameState.get_mission_grade(mid)
		var is_sq := bool(m["is_sidequest"])
		var is_boss := bool(m["is_boss"])

		var row := PanelContainer.new()
		var border := HellTheme.COL_GOLD if is_sq else (HellTheme.COL_CRIMSON_BRIGHT if is_boss else (HellTheme.COL_HP_GREEN if cleared else HellTheme.COL_IRON))
		var bg_c := Color(0.14, 0.08, 0.11, 0.92) if unlocked else Color(0.08, 0.06, 0.08, 0.65)
		row.add_theme_stylebox_override("panel", HellTheme.make_panel(bg_c, border, 2, 8, 10, 7))
		mission_list_box.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)

		# Left: Clean Mission ID + Name + Wave Count
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		hb.add_child(info)

		var tag := " [BOSS]" if is_boss else (" [NPC]" if is_sq else "")
		var lbl_col := HellTheme.COL_GOLD if is_sq else (HellTheme.COL_CRIMSON_BRIGHT if is_boss else (HellTheme.COL_TEXT if unlocked else HellTheme.COL_TEXT_DIM))
		info.add_child(HellTheme.make_label("%s%s" % [m["display_title"], tag], 16, lbl_col))
		info.add_child(HellTheme.make_label("%s  •  %d Waves" % [m["subtitle"], m["waves"].size()], 13, HellTheme.COL_TEXT_DIM))

		# Center: Visual Reward Pills (HC Icon + XP Icon with tooltips)
		var hc_rew := HellTheme.make_icon_pill(HellTheme.ICON_HC, "+%d" % int(m["bonus_hc"]), HellTheme.COL_GOLD, 13)
		TooltipManager.bind_currency(hc_rew, "hc")
		hb.add_child(hc_rew)
		var xp_rew := HellTheme.make_icon_pill(HellTheme.ICON_XP, "+%d" % int(m["bonus_xp"]), HellTheme.COL_XP_CYAN, 13)
		TooltipManager.bind_currency(xp_rew, "xp")
		hb.add_child(xp_rew)

		# Best Grade Stamp (F..SSS)
		var g_badge := HellTheme.make_grade_badge(grade, 16)
		TooltipManager.bind(g_badge, "Best Mission Grade", "Performance Rating", "Grades range from F (1.0x rewards) to SSS (3.0x rewards + bonus material drops) based on clear speed, damage taken, and combat efficiency.", HellTheme.ICON_XP, HellTheme.COL_GOLD)
		hb.add_child(g_badge)

		var play_btn := Button.new()
		play_btn.custom_minimum_size = Vector2(106, 38)
		play_btn.text = "LOCKED" if not unlocked else ("REPLAY" if cleared else "DEPLOY")
		play_btn.disabled = not unlocked
		HellTheme.style_button(play_btn, border, Color(0.22, 0.08, 0.10) if not cleared else Color(0.12, 0.15, 0.12))
		play_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			launch_mission.emit(mid, false)
		)
		hb.add_child(play_btn)
