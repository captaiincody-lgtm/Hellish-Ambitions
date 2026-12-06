extends Control
## Layer 2 Permanent Base Builder, Equipment Forge, Bomb Shop, Alchemy & Raid Defense Hub.
## Clean card-based UI with HC coin icons, defense shield pill, and live Neil sprite preview.

signal back_to_map
signal launch_raid

var active_tab: String = "build"  # build, gear, bombs, crew
var content_box: VBoxContainer
var diorama_stage: Control
var hc_lbl: Label
var def_lbl: Label
var raid_lbl: Label
var loadout_title_lbl: Label
var preview_rig: CharacterRig
var preview_chips_box: GridContainer
var tab_btns: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("base_sanctuary")
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var backdrop := AnimatedBackdrop.new()
	backdrop.mode = "layer2"
	backdrop.z_index = -5
	add_child(backdrop)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.06, 0.03, 0.06, 0.72)
	add_child(shade)

	var root_v := VBoxContainer.new()
	root_v.anchor_left = 0.02
	root_v.anchor_right = 0.98
	root_v.anchor_top = 0.015
	root_v.anchor_bottom = 0.985
	root_v.add_theme_constant_override("separation", 8)
	add_child(root_v)

	# Sleek Visual Header with Icon Pills
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.10, 0.05, 0.08, 0.96), HellTheme.COL_EMBER, 2, 10, 14, 7))
	root_v.add_child(header)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	header.add_child(hrow)

	hrow.add_child(HellTheme.make_label("SANCTUARY BASE", 22, HellTheme.COL_EMBER))

	var hc_p := HellTheme.make_icon_pill(HellTheme.ICON_HC, "0", HellTheme.COL_GOLD, 15)
	hc_lbl = hc_p.find_child("ValueLabel", true, false)
	TooltipManager.bind_currency(hc_p, "hc")
	hrow.add_child(hc_p)

	var def_p := HellTheme.make_icon_pill(HellTheme.ICON_DEF, "DEF 0", HellTheme.COL_TOXIC, 15)
	def_lbl = def_p.find_child("ValueLabel", true, false)
	TooltipManager.bind_currency(def_p, "base_def")
	hrow.add_child(def_p)

	var raid_p := HellTheme.make_icon_pill(HellTheme.ICON_BOSS, "Threat 0%", HellTheme.COL_CRIMSON_BRIGHT, 14)
	raid_lbl = raid_p.find_child("ValueLabel", true, false)
	TooltipManager.bind_currency(raid_p, "raid_threat")
	hrow.add_child(raid_p)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(sp)

	var raid_btn := Button.new()
	raid_btn.text = "Defend Raid"
	HellTheme.style_button(raid_btn, HellTheme.COL_CRIMSON_BRIGHT, Color(0.28, 0.06, 0.08))
	raid_btn.pressed.connect(func():
		AudioManager.play_sfx("raid_horn", 0.02)
		launch_raid.emit()
	)
	hrow.add_child(raid_btn)

	var map_btn := Button.new()
	map_btn.text = "Layer Map"
	HellTheme.style_button(map_btn, HellTheme.COL_GOLD, Color(0.18, 0.09, 0.10))
	map_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		back_to_map.emit()
	)
	hrow.add_child(map_btn)

	# Living Animated Sanctuary Camp Diorama Strip (Animated Neil, Socia & Recruited NPCs working!)
	var diorama_panel := PanelContainer.new()
	diorama_panel.custom_minimum_size = Vector2(0, 128)
	diorama_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.08, 0.04, 0.07, 0.86), HellTheme.COL_CRIMSON, 2, 10, 6, 4))
	root_v.add_child(diorama_panel)

	diorama_stage = Control.new()
	diorama_stage.clip_contents = true
	diorama_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diorama_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diorama_panel.add_child(diorama_stage)

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	root_v.add_child(tabs)

	var tab_defs := [
		["build", "Build & Fortify"],
		["gear", "Weapons & Armor"],
		["bombs", "Bombs & Alchemy"],
		["crew", "Specialists"]
	]
	for td in tab_defs:
		var b := Button.new()
		b.text = td[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			active_tab = td[0]
			_refresh()
		)
		tabs.add_child(b)
		tab_btns[td[0]] = b

	# Body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_v.add_child(body)

	var preview_panel := PanelContainer.new()
	preview_panel.custom_minimum_size = Vector2(275, 0)
	preview_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.08, 0.04, 0.07, 0.94), HellTheme.COL_CRIMSON, 2, 10, 12, 8))
	body.add_child(preview_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	preview_panel.add_child(pv)
	loadout_title_lbl = HellTheme.make_label("NEIL LOADOUT  •  LV.1", 14, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	pv.add_child(loadout_title_lbl)

	var rig_holder := Control.new()
	rig_holder.custom_minimum_size = Vector2(220, 178)
	pv.add_child(rig_holder)

	preview_rig = CharacterRig.new()
	preview_rig.rig_type = "neil"
	preview_rig.scale = Vector2(1.10, 1.10)
	preview_rig.position = Vector2(122, 168)
	rig_holder.add_child(preview_rig)

	preview_chips_box = GridContainer.new()
	preview_chips_box.columns = 2
	preview_chips_box.add_theme_constant_override("h_separation", 6)
	preview_chips_box.add_theme_constant_override("v_separation", 6)
	pv.add_child(preview_chips_box)

	var main_panel := PanelContainer.new()
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.94), HellTheme.COL_CRIMSON, 2, 10, 12, 10))
	body.add_child(main_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_panel.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 8)
	scroll.add_child(content_box)


func _make_cost_strip(hc_cost: int, mats: Dictionary) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	var hc_ok := GameState.hc >= hc_cost
	var hc_pill := HellTheme.make_icon_pill(HellTheme.ICON_HC, str(hc_cost), HellTheme.COL_GOLD if hc_ok else HellTheme.COL_CRIMSON_BRIGHT, 12)
	TooltipManager.bind_currency(hc_pill, "hc")
	flow.add_child(hc_pill)
	for k in mats.keys():
		var m_info: Dictionary = GameData.MATERIALS[k]
		var have := GameState.get_material_count(k)
		var need := int(mats[k])
		var chip := HellTheme.make_material_chip(
			str(m_info.get("icon", "")),
			str(m_info["name"]),
			"%d/%d" % [have, need],
			HellTheme.COL_TOXIC if have >= need else HellTheme.COL_CRIMSON_BRIGHT
		)
		TooltipManager.bind_material(chip, k)
		flow.add_child(chip)
	return flow


func _refresh() -> void:
	hc_lbl.text = str(GameState.hc)
	def_lbl.text = "DEF %d" % GameState.get_base_defense_rating()
	raid_lbl.text = "Threat %d%%" % GameState.raid_threat
	loadout_title_lbl.text = "NEIL LOADOUT  •  LV.%d" % GameState.level

	var w := GameData.get_weapon(GameState.equipped_weapon)
	var a := GameData.get_armor(GameState.equipped_armor)
	var b := GameData.get_bomb(GameState.equipped_bomb)
	preview_rig.weapon_visual = w.get("visual", "none")
	preview_rig.armor_visual = a.get("visual", "jeans_only")

	for c in preview_chips_box.get_children():
		c.queue_free()
	var chips := [
		["atk", "ATTACK", str(GameState.get_attack()), HellTheme.COL_EMBER],
		["def", "DEFENSE", str(GameState.get_defense()), HellTheme.COL_TEXT],
		["max_hp", "MAX HP", str(GameState.get_max_hp()), HellTheme.COL_HP_GREEN],
		["crit_chance", "CRIT CHANCE", "%d%%" % int(round(GameState.get_crit_chance() * 100.0)), HellTheme.COL_GOLD],
		["crit_mult", "CRIT MULT", "%d%%" % int(round(GameState.get_crit_multiplier() * 100.0)), HellTheme.COL_EMBER],
		["bombs", "BOMBS", "x%d" % GameState.get_bomb_count(), HellTheme.COL_CRIMSON_BRIGHT]
	]
	for ch in chips:
		var pc := HellTheme.make_stat_chip(ch[1], ch[2], ch[3])
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if ch[0] == "bombs":
			TooltipManager.bind_bomb(pc, b)
		else:
			TooltipManager.bind_stat(pc, ch[0])
		preview_chips_box.add_child(pc)

	for k in tab_btns.keys():
		var btn: Button = tab_btns[k]
		var sel: bool = (str(k) == active_tab)
		HellTheme.style_button(btn, HellTheme.COL_GOLD if sel else HellTheme.COL_IRON, Color(0.24, 0.09, 0.10) if sel else Color(0.12, 0.07, 0.10))

	for c in content_box.get_children():
		c.queue_free()

	_refresh_diorama()

	match active_tab:
		"build":
			_render_build_tab()
		"gear":
			_render_gear_tab()
		"bombs":
			_render_bombs_tab()
		"crew":
			_render_crew_tab()


func _refresh_diorama() -> void:
	if diorama_stage == null:
		return
	for c in diorama_stage.get_children():
		c.queue_free()

	# Floor line
	var floor_bar := ColorRect.new()
	floor_bar.anchor_left = 0.0
	floor_bar.anchor_right = 1.0
	floor_bar.anchor_top = 0.86
	floor_bar.anchor_bottom = 1.0
	floor_bar.color = Color(0.16, 0.11, 0.15, 0.9)
	diorama_stage.add_child(floor_bar)

	# Animated Socia & Neil idling at Sanctuary Camp!
	var actors: Array = [
		{"rig": "socia", "x": 110.0, "label": "Socia", "col": HellTheme.COL_GOLD, "facing": 1},
		{"rig": "neil", "x": 225.0, "label": "Neil", "col": HellTheme.COL_EMBER, "facing": 1}
	]
	var npc_slots := [
		{"id": "vex", "rig": "npc_vex", "x": 430.0, "label": "Vex (Foundry)", "col": HellTheme.COL_EMBER},
		{"id": "bram", "rig": "npc_bram", "x": 640.0, "label": "Bram (Armor)", "col": HellTheme.COL_GOLD},
		{"id": "mirella", "rig": "npc_mirella", "x": 850.0, "label": "Mirella (Alchemy)", "col": HellTheme.COL_HP_GREEN},
		{"id": "krag", "rig": "npc_krag", "x": 1060.0, "label": "Krag (Bombs)", "col": HellTheme.COL_CRIMSON_BRIGHT}
	]
	for ns in npc_slots:
		if GameState.recruited_npcs.has(ns["id"]):
			actors.append({"rig": ns["rig"], "x": ns["x"], "label": ns["label"], "col": ns["col"], "facing": -1})

	for a in actors:
		var rig := CharacterRig.new()
		rig.rig_type = a["rig"]
		rig.facing = int(a["facing"])
		rig.scale = Vector2(0.68, 0.68)
		rig.position = Vector2(float(a["x"]), 104.0)
		if a["rig"] == "neil":
			rig.weapon_visual = GameData.get_weapon(GameState.equipped_weapon).get("visual", "none")
			rig.armor_visual = GameData.get_armor(GameState.equipped_armor).get("visual", "jeans_only")
		diorama_stage.add_child(rig)
		var tag := HellTheme.make_label(a["label"], 11, a["col"], HORIZONTAL_ALIGNMENT_CENTER)
		tag.position = Vector2(float(a["x"]) - 65.0, 102.0)
		tag.custom_minimum_size = Vector2(130, 18)
		diorama_stage.add_child(tag)


func _render_build_tab() -> void:
	for b in GameData.BUILDINGS:
		var bid: String = b["id"]
		var cur_lv := int(GameState.buildings.get(bid, 0))
		var max_lv := int(b["max_level"])
		var check := GameState.can_build_or_upgrade(bid)
		var cost := GameState.get_building_upgrade_cost(bid)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_EMBER if cur_lv > 0 else HellTheme.COL_IRON, 2, 8, 12, 8))
		TooltipManager.bind(card, str(b["name"]), "Sanctuary Structure", "%s\n\n+%d Base Defense per level." % [str(b["bonus_desc"]), int(b["defense_per_lv"])], HellTheme.ICON_DEF, HellTheme.COL_EMBER)
		content_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		hb.add_child(info)

		info.add_child(HellTheme.make_label("%s  •  Lv.%d / %d" % [b["name"], cur_lv, max_lv], 16, HellTheme.COL_TEXT))
		info.add_child(HellTheme.make_label(b["bonus_desc"], 13, HellTheme.COL_TEXT_DIM))
		if cur_lv < max_lv:
			info.add_child(_make_cost_strip(int(cost["hc"]), cost["mats"]))

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(165, 44)
		if cur_lv >= max_lv:
			act_btn.text = "MAXED"
			act_btn.disabled = true
		elif not bool(check["ok"]):
			act_btn.text = check["reason"]
			act_btn.disabled = true
		else:
			act_btn.text = "BUILD" if cur_lv == 0 else "UPGRADE Lv.%d" % (cur_lv + 1)
		HellTheme.style_button(act_btn, HellTheme.COL_EMBER if bool(check["ok"]) else HellTheme.COL_IRON)
		act_btn.pressed.connect(func():
			if GameState.build_or_upgrade(bid):
				_refresh()
		)
		hb.add_child(act_btn)


func _render_gear_tab() -> void:
	var wf_lv := int(GameState.buildings.get("weapons_foundry", 0))
	var aw_lv := int(GameState.buildings.get("armor_workshop", 0))

	content_box.add_child(HellTheme.make_label("WEAPONS  •  VEX'S FOUNDRY (Lv.%d)" % wf_lv, 16, HellTheme.COL_EMBER))
	for w in GameData.WEAPONS:
		var wid: String = w["id"]
		var owned := wid in GameState.owned_weapons
		var equipped := (GameState.equipped_weapon == wid)
		var req_lv := int(w["req_level"])
		var unlocked := wf_lv >= req_lv

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_GOLD if equipped else HellTheme.COL_IRON, 2, 8, 12, 8))
		TooltipManager.bind_weapon(card, w)
		content_box.add_child(card)
		var hb := HBoxContainer.new()
		card.add_child(hb)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		hb.add_child(info)
		info.add_child(HellTheme.make_label("%s   (+%d ATK, +%d%% Crit, +%d%% Mult)" % [
			w["name"], int(w["atk"]),
			int(round(float(w["crit"]) * 100.0)),
			int(round(float(w.get("crit_mult", 0.0)) * 100.0))
		], 15, HellTheme.COL_TEXT))
		if not owned:
			info.add_child(_make_cost_strip(int(w["cost_hc"]), w["cost_mats"]))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150, 40)
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif owned:
			btn.text = "EQUIP"
		elif not unlocked:
			btn.text = "Foundry Lv.%d" % req_lv
			btn.disabled = true
		else:
			btn.text = "CRAFT"
			btn.disabled = not GameState.can_afford(int(w["cost_hc"]), w["cost_mats"])
		HellTheme.style_button(btn, HellTheme.COL_GOLD if owned else HellTheme.COL_EMBER)
		btn.pressed.connect(func():
			if owned:
				GameState.equip_weapon(wid)
			else:
				GameState.craft_weapon(wid)
			_refresh()
		)
		hb.add_child(btn)

	content_box.add_child(HellTheme.make_label("ARMOR  •  BRAM'S WORKSHOP (Lv.%d)" % aw_lv, 16, HellTheme.COL_GOLD))
	for a in GameData.ARMORS:
		var aid: String = a["id"]
		var owned := aid in GameState.owned_armors
		var equipped := (GameState.equipped_armor == aid)
		var req_lv := int(a["req_level"])
		var unlocked := aw_lv >= req_lv

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_GOLD if equipped else HellTheme.COL_IRON, 2, 8, 12, 8))
		TooltipManager.bind_armor(card, a)
		content_box.add_child(card)
		var hb := HBoxContainer.new()
		card.add_child(hb)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		hb.add_child(info)
		info.add_child(HellTheme.make_label("%s   (+%d DEF, +%d HP)" % [a["name"], int(a["def"]), int(a["hp"])], 15, HellTheme.COL_TEXT))
		if not owned:
			info.add_child(_make_cost_strip(int(a["cost_hc"]), a["cost_mats"]))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(150, 40)
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif owned:
			btn.text = "EQUIP"
		elif not unlocked:
			btn.text = "Workshop Lv.%d" % req_lv
			btn.disabled = true
		else:
			btn.text = "CRAFT"
			btn.disabled = not GameState.can_afford(int(a["cost_hc"]), a["cost_mats"])
		HellTheme.style_button(btn, HellTheme.COL_GOLD if owned else HellTheme.COL_EMBER)
		btn.pressed.connect(func():
			if owned:
				GameState.equip_armor(aid)
			else:
				GameState.craft_armor(aid)
			_refresh()
		)
		hb.add_child(btn)


func _render_bombs_tab() -> void:
	var shed_lv := int(GameState.buildings.get("bomb_workshop", 0))
	var lab_lv := int(GameState.buildings.get("alchemy_lab", 0))

	content_box.add_child(HellTheme.make_label("KRAG'S BOMBS (Shed Lv.%d)  •  Skill [E]" % shed_lv, 16, HellTheme.COL_EMBER))
	for b in GameData.BOMBS:
		var bid: String = b["id"]
		var count := GameState.get_bomb_count(bid)
		var is_eq := (GameState.equipped_bomb == bid)
		var unlocked := shed_lv >= int(b["req_level"])

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_EMBER if is_eq else HellTheme.COL_IRON, 2, 8, 12, 8))
		TooltipManager.bind_bomb(card, b)
		content_box.add_child(card)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		hb.add_child(info)
		info.add_child(HellTheme.make_label("%s  (x%d)  •  %d AoE DMG" % [b["name"], count, int(b["dmg"])], 15, HellTheme.COL_TEXT))
		info.add_child(_make_cost_strip(int(b["cost_hc"]), b["cost_mats"]))

		var eq_btn := Button.new()
		eq_btn.text = "ACTIVE" if is_eq else "EQUIP"
		eq_btn.disabled = is_eq or not unlocked
		HellTheme.style_button(eq_btn, HellTheme.COL_GOLD)
		eq_btn.pressed.connect(func():
			GameState.equipped_bomb = bid
			GameState.save_game()
			_refresh()
		)
		hb.add_child(eq_btn)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(130, 40)
		buy_btn.text = "Shed Lv.%d" % int(b["req_level"]) if not unlocked else "CRAFT x3"
		buy_btn.disabled = (not unlocked) or (not GameState.can_afford(int(b["cost_hc"]), b["cost_mats"]))
		HellTheme.style_button(buy_btn, HellTheme.COL_EMBER)
		buy_btn.pressed.connect(func():
			if GameState.craft_bomb(bid, 3):
				_refresh()
		)
		hb.add_child(buy_btn)

	content_box.add_child(HellTheme.make_label("MIRELLA'S ALCHEMY (Lab Lv.%d)  •  Heal Flask [R]" % lab_lv, 16, HellTheme.COL_HP_GREEN))
	var alch_row := HBoxContainer.new()
	alch_row.add_theme_constant_override("separation", 8)
	content_box.add_child(alch_row)
	var hc1 := HellTheme.make_stat_chip("HEAL POWER", "+%d HP" % GameState.get_heal_amount(), HellTheme.COL_HP_GREEN)
	hc1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TooltipManager.bind(hc1, "Heal Flask Power", "Alchemy [R]", "HP restored when pressing [R] in combat. Scales with Max HP, Mirella's Alchemy Lab level, and Intelligence.", HellTheme.ICON_VIT, HellTheme.COL_HP_GREEN)
	var hc2 := HellTheme.make_stat_chip("COOLDOWN", "%.1fs" % GameState.get_heal_cooldown(), HellTheme.COL_GOLD)
	hc2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TooltipManager.bind(hc2, "Heal Flask Cooldown", "Alchemy [R]", "Seconds between Heal Flask uses in combat. Upgrading Mirella's Alchemy Lab shortens cooldown down to 5.5s.", HellTheme.ICON_INT, HellTheme.COL_GOLD)
	alch_row.add_child(hc1)
	alch_row.add_child(hc2)


func _render_crew_tab() -> void:
	for npc_id in GameData.NPCS.keys():
		var npc: Dictionary = GameData.NPCS[npc_id]
		var recruited := GameState.recruited_npcs.has(npc_id)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_GOLD if recruited else HellTheme.COL_IRON, 2, 8, 12, 8))
		content_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(78, 78)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if ResourceLoader.exists(npc["portrait"]):
			tr.texture = load(npc["portrait"])
		if not recruited:
			tr.modulate = Color(0.25, 0.25, 0.28, 0.8)
		hb.add_child(tr)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)
		vb.add_child(HellTheme.make_label(
			"%s — %s  [%s]" % [npc["name"], npc["role"], "RECRUITED" if recruited else "Layer %s" % npc["sidequest_id"]],
			16, HellTheme.COL_EMBER if recruited else HellTheme.COL_TEXT_DIM
		))
		var q_lbl := HellTheme.make_label(
			'"%s"' % npc["quote"] if recruited else "Rescue in Sidequest Layer %s" % npc["sidequest_id"],
			13, HellTheme.COL_TEXT
		)
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(q_lbl)
