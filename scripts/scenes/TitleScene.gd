extends Control
## Atmospheric Title Screen for Hellish Ambitions.

signal start_new_game
signal continue_game


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("title_abyss")
	_build_ui()


func _build_ui() -> void:
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://assets/art/backgrounds/title_gates_bg.png"):
		bg.texture = load("res://assets/art/backgrounds/title_gates_bg.png")
	add_child(bg)

	var grad := ColorRect.new()
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.color = Color(0.04, 0.01, 0.04, 0.42)
	add_child(grad)

	var center := VBoxContainer.new()
	center.anchor_left = 0.22
	center.anchor_right = 0.78
	center.anchor_top = 0.12
	center.anchor_bottom = 0.88
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 18)
	add_child(center)

	var title := HellTheme.make_label("HELLISH AMBITIONS", 62, HellTheme.COL_CRIMSON_BRIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", Color(0.04, 0.01, 0.03))
	title.add_theme_constant_override("outline_size", 10)
	center.add_child(title)

	var sub := HellTheme.make_label(
		"Infinite Layers. One Scrap of Denim. Zero Mercy.",
		20, HellTheme.COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER
	)
	center.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 26)
	center.add_child(spacer)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.08, 0.04, 0.07, 0.90), HellTheme.COL_CRIMSON, 3, 12, 26, 22))
	center.add_child(card)

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	card.add_child(btns)

	if GameState.has_save():
		var cont_btn := Button.new()
		cont_btn.text = "Continue Journey (Lv.%d  |  %d HC)" % [GameState.level, GameState.hc]
		cont_btn.custom_minimum_size = Vector2(360, 52)
		cont_btn.add_theme_font_size_override("font_size", 18)
		HellTheme.style_button(cont_btn, HellTheme.COL_GOLD, Color(0.22, 0.09, 0.10))
		cont_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			continue_game.emit()
		)
		btns.add_child(cont_btn)

	var new_btn := Button.new()
	new_btn.text = "Enter the Gates (New Game)"
	new_btn.custom_minimum_size = Vector2(360, 52)
	new_btn.add_theme_font_size_override("font_size", 18)
	HellTheme.style_button(new_btn, HellTheme.COL_CRIMSON_BRIGHT, Color(0.20, 0.06, 0.09))
	new_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		start_new_game.emit()
	)
	btns.add_child(new_btn)

	var audio_row := HBoxContainer.new()
	audio_row.alignment = BoxContainer.ALIGNMENT_CENTER
	audio_row.add_theme_constant_override("separation", 12)
	btns.add_child(audio_row)

	var m_btn := Button.new()
	m_btn.text = "Music: OFF" if AudioManager.music_muted else "Music: ON"
	HellTheme.style_button(m_btn, HellTheme.COL_IRON)
	m_btn.pressed.connect(func():
		var muted := AudioManager.toggle_music_mute()
		m_btn.text = "Music: OFF" if muted else "Music: ON"
	)
	audio_row.add_child(m_btn)

	var s_btn := Button.new()
	s_btn.text = "SFX: OFF" if AudioManager.sfx_muted else "SFX: ON"
	HellTheme.style_button(s_btn, HellTheme.COL_IRON)
	s_btn.pressed.connect(func():
		var muted := AudioManager.toggle_sfx_mute()
		s_btn.text = "SFX: OFF" if muted else "SFX: ON"
	)
	audio_row.add_child(s_btn)

	var controls_lbl := HellTheme.make_label(
		"Combat Keys: [1] Dash-Punch  [2] Flurry Kick  [3] Stomp  [SPACE] Timed Parry  [Q] Socia  [E] Bomb  [R] Heal",
		14, HellTheme.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER
	)
	center.add_child(controls_lbl)
