extends Control
## Layer 2 Permanent Base Builder, Equipment Forge, Bomb Shop, Alchemy & Raid Defense Hub.

signal back_to_map
signal launch_raid

var active_tab: String = "build"  # build, gear, bombs, crew
var content_box: VBoxContainer
var header_stats_lbl: Label
var preview_rig: CharacterRig
var tab_btns: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("base_sanctuary")
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/art/backgrounds/layer2_gothic_ruins_bg.png"):
		bg.texture = load("res://assets/art/backgrounds/layer2_gothic_ruins_bg.png")
	add_child(bg)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.06, 0.03, 0.06, 0.78)
	add_child(shade)

	var root_v := VBoxContainer.new()
	root_v.anchor_left = 0.02
	root_v.anchor_right = 0.98
	root_v.anchor_top = 0.02
	root_v.anchor_bottom = 0.98
	root_v.add_theme_constant_override("separation", 10)
	add_child(root_v)

	# Header
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.10, 0.05, 0.08, 0.96), HellTheme.COL_EMBER, 2, 10, 14, 10))
	root_v.add_child(header)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 12)
	header.add_child(hrow)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hrow.add_child(title_box)
	title_box.add_child(HellTheme.make_label("LAYER 2 SANCTUARY BASE", 25, HellTheme.COL_EMBER))
	header_stats_lbl = HellTheme.make_label("", 15, HellTheme.COL_TEXT)
	title_box.add_child(header_stats_lbl)

	var raid_btn := Button.new()
	raid_btn.text = "Defend Base Raid"
	HellTheme.style_button(raid_btn, HellTheme.COL_CRIMSON_BRIGHT, Color(0.28, 0.06, 0.08))
	raid_btn.pressed.connect(func():
		AudioManager.play_sfx("raid_horn", 0.02)
		launch_raid.emit()
	)
	hrow.add_child(raid_btn)

	var map_btn := Button.new()
	map_btn.text = "Back to Layer Map"
	HellTheme.style_button(map_btn, HellTheme.COL_GOLD, Color(0.18, 0.09, 0.10))
	map_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		back_to_map.emit()
	)
	hrow.add_child(map_btn)

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	root_v.add_child(tabs)

	var tab_defs := [
		["build", "1. Build & Fortify Base"],
		["gear", "2. Weapons & Armor Forge"],
		["bombs", "3. Bombs & Alchemy"],
		["crew", "4. Specialists & Defenses"]
	]
	for td in tab_defs:
		var b := Button.new()
		b.text = td[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 42)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			active_tab = td[0]
			_refresh()
		)
		tabs.add_child(b)
		tab_btns[td[0]] = b

	# Body: Left live preview of Neil + Right scrollable content
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_v.add_child(body)

	var preview_panel := PanelContainer.new()
	preview_panel.custom_minimum_size = Vector2(260, 0)
	preview_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.08, 0.04, 0.07, 0.94), HellTheme.COL_CRIMSON, 2, 10, 12, 12))
	body.add_child(preview_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	preview_panel.add_child(pv)
	pv.add_child(HellTheme.make_label("NEIL LOADOUT PREVIEW", 16, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER))

	var rig_holder := Control.new()
	rig_holder.custom_minimum_size = Vector2(220, 220)
	pv.add_child(rig_holder)

	preview_rig = CharacterRig.new()
	preview_rig.rig_type = "neil"
	preview_rig.scale = Vector2(1.32, 1.32)
	preview_rig.position = Vector2(115, 204)
	rig_holder.add_child(preview_rig)

	var gear_info := HellTheme.make_label("", 14, HellTheme.COL_TEXT)
	gear_info.name = "GearInfo"
	gear_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(gear_info)

	var main_panel := PanelContainer.new()
	main_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_panel.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.94), HellTheme.COL_CRIMSON, 2, 10, 14, 14))
	body.add_child(main_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_panel.add_child(scroll)

	content_box = VBoxContainer.new()
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.add_theme_constant_override("separation", 10)
	scroll.add_child(content_box)


func _format_cost(hc_cost: int, mats: Dictionary) -> String:
	var parts: PackedStringArray = ["%d HC" % hc_cost]
	for k in mats.keys():
		var m_name: String = GameData.MATERIALS[k]["name"]
		var have := GameState.get_material_count(k)
		var need := int(mats[k])
		parts.append("%s %d/%d" % [m_name, have, need])
	return "  |  ".join(parts)


func _refresh() -> void:
	header_stats_lbl.text = (
		"HC: %d   |   Base Defense Rating: %d   |   Raid Threat: %d%%   |   Raids Repelled: %d"
		% [GameState.hc, GameState.get_base_defense_rating(), GameState.raid_threat, GameState.raids_defended]
	)

	var w := GameData.get_weapon(GameState.equipped_weapon)
	var a := GameData.get_armor(GameState.equipped_armor)
	preview_rig.weapon_visual = w.get("visual", "none")
	preview_rig.armor_visual = a.get("visual", "jeans_only")

	var gear_info: Label = preview_rig.get_parent().get_parent().get_node("GearInfo")
	gear_info.text = (
		"ATK: %d  |  DEF: %d\nMax HP: %d\nCrit: %d%%\n\nWeapon:\n%s\n\nArmor:\n%s\n\nActive Bomb:\n%s (x%d)"
		% [
			GameState.get_attack(), GameState.get_defense(), GameState.get_max_hp(),
			int(GameState.get_crit_chance() * 100.0),
			w["name"], a["name"],
			GameData.get_bomb(GameState.equipped_bomb)["name"], GameState.get_bomb_count()
		]
	)

	for k in tab_btns.keys():
		var btn: Button = tab_btns[k]
		var sel: bool = (str(k) == active_tab)
		HellTheme.style_button(btn, HellTheme.COL_GOLD if sel else HellTheme.COL_IRON, Color(0.24, 0.09, 0.10) if sel else Color(0.12, 0.07, 0.10))

	for c in content_box.get_children():
		c.queue_free()

	match active_tab:
		"build":
			_render_build_tab()
		"gear":
			_render_gear_tab()
		"bombs":
			_render_bombs_tab()
		"crew":
			_render_crew_tab()


func _render_build_tab() -> void:
	content_box.add_child(HellTheme.make_label("CONSTRUCT & UPGRADE BASE STRUCTURES", 18, HellTheme.COL_GOLD))
	for b in GameData.BUILDINGS:
		var bid: String = b["id"]
		var cur_lv := int(GameState.buildings.get(bid, 0))
		var max_lv := int(b["max_level"])
		var check := GameState.can_build_or_upgrade(bid)
		var cost := GameState.get_building_upgrade_cost(bid)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_EMBER if cur_lv > 0 else HellTheme.COL_IRON, 2, 8, 12, 10))
		content_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)

		info.add_child(HellTheme.make_label("%s   (Lv.%d / %d)" % [b["name"], cur_lv, max_lv], 17, HellTheme.COL_TEXT))
		info.add_child(HellTheme.make_label(b["bonus_desc"], 14, HellTheme.COL_TEXT_DIM))
		if cur_lv < max_lv:
			info.add_child(HellTheme.make_label("Cost: " + _format_cost(int(cost["hc"]), cost["mats"]), 13, HellTheme.COL_GOLD))

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(180, 46)
		if cur_lv >= max_lv:
			act_btn.text = "MAXED"
			act_btn.disabled = true
		elif not bool(check["ok"]):
			act_btn.text = check["reason"]
			act_btn.disabled = true
		else:
			act_btn.text = "CONSTRUCT" if cur_lv == 0 else "UPGRADE Lv.%d" % (cur_lv + 1)
		HellTheme.style_button(act_btn, HellTheme.COL_EMBER if bool(check["ok"]) else HellTheme.COL_IRON)
		act_btn.pressed.connect(func():
			if GameState.build_or_upgrade(bid):
				_refresh()
		)
		hb.add_child(act_btn)


func _render_gear_tab() -> void:
	var wf_lv := int(GameState.buildings.get("weapons_foundry", 0))
	var aw_lv := int(GameState.buildings.get("armor_workshop", 0))

	content_box.add_child(HellTheme.make_label("WEAPONS — VEX'S FOUNDRY (Lv.%d)" % wf_lv, 18, HellTheme.COL_EMBER))
	for w in GameData.WEAPONS:
		var wid: String = w["id"]
		var owned := wid in GameState.owned_weapons
		var equipped := (GameState.equipped_weapon == wid)
		var req_lv := int(w["req_level"])
		var unlocked := wf_lv >= req_lv

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_GOLD if equipped else HellTheme.COL_IRON, 2, 8, 12, 8))
		content_box.add_child(card)

		var hb := HBoxContainer.new()
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(HellTheme.make_label("%s   (+%d ATK, +%d%% Crit)" % [w["name"], int(w["atk"]), int(float(w["crit"]) * 100.0)], 16, HellTheme.COL_TEXT))
		info.add_child(HellTheme.make_label(w["desc"], 13, HellTheme.COL_TEXT_DIM))
		if not owned:
			info.add_child(HellTheme.make_label("Craft Cost: " + _format_cost(int(w["cost_hc"]), w["cost_mats"]), 13, HellTheme.COL_GOLD))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(165, 42)
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif owned:
			btn.text = "EQUIP"
		elif not unlocked:
			btn.text = "Need Foundry Lv.%d" % req_lv
			btn.disabled = true
		else:
			btn.text = "CRAFT & EQUIP"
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

	content_box.add_child(HellTheme.make_label("ARMOR — BRAM'S WORKSHOP (Lv.%d)" % aw_lv, 18, HellTheme.COL_GOLD))
	for a in GameData.ARMORS:
		var aid: String = a["id"]
		var owned := aid in GameState.owned_armors
		var equipped := (GameState.equipped_armor == aid)
		var req_lv := int(a["req_level"])
		var unlocked := aw_lv >= req_lv

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_GOLD if equipped else HellTheme.COL_IRON, 2, 8, 12, 8))
		content_box.add_child(card)

		var hb := HBoxContainer.new()
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(HellTheme.make_label("%s   (+%d DEF, +%d HP)" % [a["name"], int(a["def"]), int(a["hp"])], 16, HellTheme.COL_TEXT))
		info.add_child(HellTheme.make_label(a["desc"], 13, HellTheme.COL_TEXT_DIM))
		if not owned:
			info.add_child(HellTheme.make_label("Craft Cost: " + _format_cost(int(a["cost_hc"]), a["cost_mats"]), 13, HellTheme.COL_GOLD))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(165, 42)
		if equipped:
			btn.text = "EQUIPPED"
			btn.disabled = true
		elif owned:
			btn.text = "EQUIP"
		elif not unlocked:
			btn.text = "Need Workshop Lv.%d" % req_lv
			btn.disabled = true
		else:
			btn.text = "CRAFT & EQUIP"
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

	content_box.add_child(HellTheme.make_label("KRAG'S BOMB SHED (Lv.%d) — Combat Skill [E]" % shed_lv, 18, HellTheme.COL_EMBER))
	for b in GameData.BOMBS:
		var bid: String = b["id"]
		var count := GameState.get_bomb_count(bid)
		var is_eq := (GameState.equipped_bomb == bid)
		var unlocked := shed_lv >= int(b["req_level"])

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_EMBER if is_eq else HellTheme.COL_IRON, 2, 8, 12, 8))
		content_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(info)
		info.add_child(HellTheme.make_label("%s   (Owned: x%d)  |  %d AoE DMG" % [b["name"], count, int(b["dmg"])], 16, HellTheme.COL_TEXT))
		info.add_child(HellTheme.make_label(b["desc"], 13, HellTheme.COL_TEXT_DIM))
		info.add_child(HellTheme.make_label("Pack of 3 Cost: " + _format_cost(int(b["cost_hc"]), b["cost_mats"]), 13, HellTheme.COL_GOLD))

		var eq_btn := Button.new()
		eq_btn.text = "ACTIVE" if is_eq else "SELECT"
		eq_btn.disabled = is_eq or not unlocked
		HellTheme.style_button(eq_btn, HellTheme.COL_GOLD)
		eq_btn.pressed.connect(func():
			GameState.equipped_bomb = bid
			GameState.save_game()
			_refresh()
		)
		hb.add_child(eq_btn)

		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(150, 42)
		buy_btn.text = "Need Shed Lv.%d" % int(b["req_level"]) if not unlocked else "CRAFT x3"
		buy_btn.disabled = (not unlocked) or (not GameState.can_afford(int(b["cost_hc"]), b["cost_mats"]))
		HellTheme.style_button(buy_btn, HellTheme.COL_EMBER)
		buy_btn.pressed.connect(func():
			if GameState.craft_bomb(bid, 3):
				_refresh()
		)
		hb.add_child(buy_btn)

	content_box.add_child(HellTheme.make_label("MIRELLA'S ALCHEMY LAB (Lv.%d) — Heal Flask [R]" % lab_lv, 18, HellTheme.COL_HP_GREEN))
	var alch_card := PanelContainer.new()
	alch_card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.11, 0.13, 0.11), HellTheme.COL_HP_GREEN, 2, 8, 12, 10))
	alch_card.add_child(HellTheme.make_label(
		"Current Heal Flask Power: +%d HP every %.1fs.\nUpgrade the Alchemy Lab in the Build tab to increase healing potency (+32%/lv) and cut cooldown!" % [GameState.get_heal_amount(), GameState.get_heal_cooldown()],
		15, HellTheme.COL_TEXT
	))
	content_box.add_child(alch_card)


func _render_crew_tab() -> void:
	content_box.add_child(HellTheme.make_label("SANCTUARY SPECIALISTS (RECRUITED VIA LAYER 2 SIDEQUESTS)", 18, HellTheme.COL_GOLD))
	for npc_id in GameData.NPCS.keys():
		var npc: Dictionary = GameData.NPCS[npc_id]
		var recruited := GameState.recruited_npcs.has(npc_id)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.13, 0.08, 0.11), HellTheme.COL_GOLD if recruited else HellTheme.COL_IRON, 2, 8, 12, 10))
		content_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		card.add_child(hb)

		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(90, 90)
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
			"%s — %s   [%s]" % [npc["name"], npc["role"], "AT SANCTUARY" if recruited else "MISSING — Clear Layer %s" % npc["sidequest_id"]],
			17, HellTheme.COL_EMBER if recruited else HellTheme.COL_TEXT_DIM
		))
		var q_lbl := HellTheme.make_label(
			'"%s"' % npc["quote"] if recruited else "Complete Sidequest Mission Layer %s to rescue and recruit %s." % [npc["sidequest_id"], npc["name"]],
			14, HellTheme.COL_TEXT
		)
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(q_lbl)
