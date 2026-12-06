extends Control
## World Map & Mission Select Hub for Layer 1 (Abandoned 90s City) & Layer 2 (Warped Gothic Ruins).

signal launch_mission(mission_id: String, is_raid: bool)
signal open_base_builder
signal back_to_title

var selected_layer: int = 1
var bg_rect: TextureRect
var mission_list_box: VBoxContainer
var stats_label: Label
var materials_label: Label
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
	bg_rect = TextureRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg_rect)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.05, 0.02, 0.06, 0.72)
	add_child(shade)

	var main_vbox := VBoxContainer.new()
	main_vbox.anchor_left = 0.02
	main_vbox.anchor_right = 0.98
	main_vbox.anchor_top = 0.02
	main_vbox.anchor_bottom = 0.98
	main_vbox.add_theme_constant_override("separation", 12)
	add_child(main_vbox)

	# ---------------- TOP HEADER ----------------
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.95), HellTheme.COL_CRIMSON, 2, 10, 14, 10))
	main_vbox.add_child(header)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 14)
	header.add_child(hrow)

	var title := HellTheme.make_label("HELL LAYER EXPEDITIONS", 26, HellTheme.COL_GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(title)

	var atlas_btn := Button.new()
	atlas_btn.text = "Hell Rift Atlas"
	HellTheme.style_button(atlas_btn, Color(0.68, 0.35, 0.92), Color(0.14, 0.07, 0.18))
	atlas_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		atlas_modal.visible = not atlas_modal.visible
	)
	hrow.add_child(atlas_btn)

	base_btn = Button.new()
	base_btn.text = "Sanctuary Base (Layer 2)"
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
	body.add_theme_constant_override("separation", 14)
	main_vbox.add_child(body)

	# LEFT COLUMN: Party & Stats
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(360, 0)
	left_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.94), HellTheme.COL_CRIMSON, 2, 10, 14, 14))
	body.add_child(left_panel)

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 12)
	left_panel.add_child(lvbox)

	# Neil portrait + Socia portrait row
	var portraits := HBoxContainer.new()
	portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	portraits.add_theme_constant_override("separation", 14)
	lvbox.add_child(portraits)

	portraits.add_child(_make_portrait_card("NEIL", "res://assets/art/portraits/neil_portrait.png", HellTheme.COL_EMBER))
	socia_badge = _make_portrait_card("SOCIA", "res://assets/art/portraits/socia_portrait.png", HellTheme.COL_GOLD)
	portraits.add_child(socia_badge)

	stats_label = HellTheme.make_label("", 15, HellTheme.COL_TEXT)
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lvbox.add_child(stats_label)

	var mat_title := HellTheme.make_label("SCAVENGED MATERIALS", 15, HellTheme.COL_GOLD)
	lvbox.add_child(mat_title)

	var mat_scroll := ScrollContainer.new()
	mat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvbox.add_child(mat_scroll)
	materials_label = HellTheme.make_label("", 14, HellTheme.COL_TEXT_DIM)
	materials_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	materials_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mat_scroll.add_child(materials_label)

	# Raid alert button (appears in Layer 2)
	raid_btn = Button.new()
	raid_btn.text = "REPEL BASE RAID!"
	raid_btn.custom_minimum_size = Vector2(0, 46)
	HellTheme.style_button(raid_btn, HellTheme.COL_CRIMSON_BRIGHT, Color(0.32, 0.06, 0.09))
	raid_btn.pressed.connect(func():
		AudioManager.play_sfx("raid_horn", 0.02)
		launch_mission.emit("raid", true)
	)
	lvbox.add_child(raid_btn)

	# RIGHT COLUMN: Layer Tabs + Mission Scroll List
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.94), HellTheme.COL_CRIMSON, 2, 10, 14, 14))
	body.add_child(right_panel)

	var rvbox := VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 10)
	right_panel.add_child(rvbox)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	rvbox.add_child(tab_row)

	layer1_btn = Button.new()
	layer1_btn.text = "Layer 1: Abandoned 90s City (25 Missions)"
	layer1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer1_btn.custom_minimum_size = Vector2(0, 44)
	layer1_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		selected_layer = 1
		_refresh()
	)
	tab_row.add_child(layer1_btn)

	layer2_btn = Button.new()
	layer2_btn.text = "Layer 2: Warped Gothic Ruins (25 + Sidequests)"
	layer2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer2_btn.custom_minimum_size = Vector2(0, 44)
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
	mission_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(mission_list_box)

	_build_atlas_modal()


func _make_portrait_card(name_txt: String, tex_path: String, accent: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.06, 0.03, 0.06), accent, 2, 8, 6, 6))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)

	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(118, 118)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(tex_path):
		tr.texture = load(tex_path)
	vb.add_child(tr)
	vb.add_child(HellTheme.make_label(name_txt, 14, accent, HORIZONTAL_ALIGNMENT_CENTER))
	return pc


func _build_atlas_modal() -> void:
	atlas_modal = PanelContainer.new()
	atlas_modal.anchor_left = 0.20
	atlas_modal.anchor_right = 0.80
	atlas_modal.anchor_top = 0.16
	atlas_modal.anchor_bottom = 0.84
	atlas_modal.visible = false
	atlas_modal.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.08, 0.04, 0.09, 0.98), Color(0.75, 0.35, 0.95), 3, 14, 22, 18))
	add_child(atlas_modal)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	atlas_modal.add_child(vb)

	vb.add_child(HellTheme.make_label("THE INFINITE LAYERS OF HELL — RIFT ATLAS", 22, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	var blurb := HellTheme.make_label(
		"Hell is an endless dark-fantasy expanse where each Layer can be wildly different from the last. Most layers connect sequentially — yet unstable Rifts jump straight across dozens of layers (such as Layer 3 directly into Layer 67).",
		15, HellTheme.COL_TEXT
	)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(blurb)

	for node in GameData.HELL_ATLAS_NODES:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.14), HellTheme.COL_IRON, 1, 8, 12, 8))
		var cv := VBoxContainer.new()
		card.add_child(cv)
		cv.add_child(HellTheme.make_label("%s   [%s]" % [node["name"], node["status"]], 16, HellTheme.COL_EMBER))
		cv.add_child(HellTheme.make_label("Connections: " + ", ".join(node["links"]), 14, HellTheme.COL_TEXT_DIM))
		vb.add_child(card)

	var close_btn := Button.new()
	close_btn.text = "Close Atlas"
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	HellTheme.style_button(close_btn, HellTheme.COL_CRIMSON)
	close_btn.pressed.connect(func(): atlas_modal.visible = false)
	vb.add_child(close_btn)


func _refresh() -> void:
	var bg_path := "res://assets/art/backgrounds/layer1_city_bg.png" if selected_layer == 1 else "res://assets/art/backgrounds/layer2_gothic_ruins_bg.png"
	if ResourceLoader.exists(bg_path):
		bg_rect.texture = load(bg_path)

	HellTheme.style_button(layer1_btn, HellTheme.COL_GOLD if selected_layer == 1 else HellTheme.COL_IRON, Color(0.24, 0.09, 0.11) if selected_layer == 1 else Color(0.12, 0.07, 0.10))
	HellTheme.style_button(layer2_btn, HellTheme.COL_GOLD if selected_layer == 2 else HellTheme.COL_IRON, Color(0.24, 0.09, 0.11) if selected_layer == 2 else Color(0.12, 0.07, 0.10))
	layer2_btn.disabled = not GameState.layer2_unlocked
	if not GameState.layer2_unlocked:
		layer2_btn.text = "Layer 2: Locked (Defeat Layer 1-25 Boss)"
	else:
		layer2_btn.text = "Layer 2: Warped Gothic Ruins (25 + Sidequests)"

	base_btn.visible = GameState.layer2_unlocked
	socia_badge.visible = GameState.socia_joined

	raid_btn.visible = GameState.layer2_unlocked and GameState.raid_threat >= 50
	if GameState.raid_threat >= 100:
		raid_btn.text = "INCOMING BASE RAID! (Threat 100% — Defend!)"
	else:
		raid_btn.text = "Intercept Raiders (Threat %d%%)" % GameState.raid_threat

	var w := GameData.get_weapon(GameState.equipped_weapon)
	var a := GameData.get_armor(GameState.equipped_armor)
	stats_label.text = (
		"Level %d  (XP: %d / %d)\n"
		+ "Hell Credits: %d HC\n"
		+ "Max HP: %d   |   ATK: %d   |   DEF: %d\n"
		+ "Weapon: %s\n"
		+ "Armor: %s\n"
		+ "Cleared: %d / %d Missions"
	) % [
		GameState.level, GameState.xp, GameState.xp_for_next_level(),
		GameState.hc,
		GameState.get_max_hp(), GameState.get_attack(), GameState.get_defense(),
		w["name"], a["name"],
		GameState.completed_missions.size(), GameData.missions.size()
	]

	var mat_lines: PackedStringArray = []
	for mat_id in GameData.MATERIALS.keys():
		var c := GameState.get_material_count(mat_id)
		if c > 0:
			mat_lines.append("• %s: %d" % [GameData.MATERIALS[mat_id]["name"], c])
	materials_label.text = "\n".join(mat_lines) if mat_lines.size() > 0 else "No materials scavenged yet. Fight monsters in Layer 1!"

	# Populate mission list
	for child in mission_list_box.get_children():
		child.queue_free()

	var list := GameData.get_missions_for_layer(selected_layer)
	for m in list:
		var mid: String = m["id"]
		var unlocked := GameState.is_mission_unlocked(mid)
		var cleared := GameState.is_mission_completed(mid)
		var is_sq := bool(m["is_sidequest"])
		var is_boss := bool(m["is_boss"])

		var row := PanelContainer.new()
		var border := HellTheme.COL_GOLD if is_sq else (HellTheme.COL_CRIMSON_BRIGHT if is_boss else (HellTheme.COL_HP_GREEN if cleared else HellTheme.COL_IRON))
		var bg_c := Color(0.14, 0.08, 0.11, 0.92) if unlocked else Color(0.08, 0.06, 0.08, 0.7)
		row.add_theme_stylebox_override("panel", HellTheme.make_panel(bg_c, border, 2, 8, 12, 8))
		mission_list_box.add_child(row)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		var tag := ""
		if cleared:
			tag = " [CLEARED]"
		elif is_boss:
			tag = " [BOSS]"
		elif is_sq:
			tag = " [NPC SIDEQUEST]"

		var lbl_col := HellTheme.COL_GOLD if is_sq else (HellTheme.COL_CRIMSON_BRIGHT if is_boss else (HellTheme.COL_TEXT if unlocked else HellTheme.COL_TEXT_DIM))
		info.add_child(HellTheme.make_label("%s%s" % [m["display_title"], tag], 17, lbl_col))
		info.add_child(HellTheme.make_label(
			"%s   |   Reward: +%d HC, +%d XP" % [m["subtitle"], int(m["bonus_hc"]), int(m["bonus_xp"])],
			14, HellTheme.COL_TEXT_DIM
		))

		var play_btn := Button.new()
		play_btn.custom_minimum_size = Vector2(130, 42)
		play_btn.text = "LOCKED" if not unlocked else ("REPLAY" if cleared else "DEPLOY")
		play_btn.disabled = not unlocked
		HellTheme.style_button(play_btn, border, Color(0.22, 0.08, 0.10) if not cleared else Color(0.12, 0.14, 0.12))
		play_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			launch_mission.emit(mid, false)
		)
		hb.add_child(play_btn)
