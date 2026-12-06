extends CanvasLayer
class_name DialogueOverlay
## Illustrated dark-fantasy cutscene dialogue overlay with portraits, typewriter text & Next/Skip controls.

signal cutscene_finished

var _lines: Array = []
var _index: int = 0
var _full_text: String = ""
var _shown_chars: float = 0.0
var _typing: bool = false

var _root: Control
var _portrait_rect: TextureRect
var _portrait_frame: PanelContainer
var _speaker_lbl: Label
var _text_lbl: RichTextLabel
var _hint_lbl: Label
var _next_btn: Button
var _skip_btn: Button


func _ready() -> void:
	layer = 50
	visible = false
	_build_ui()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.03, 0.01, 0.04, 0.72)
	_root.add_child(dimmer)

	# Bottom dialogue box
	var box := PanelContainer.new()
	box.anchor_left = 0.06
	box.anchor_right = 0.94
	box.anchor_top = 0.64
	box.anchor_bottom = 0.95
	box.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.09, 0.05, 0.08, 0.97), HellTheme.COL_CRIMSON, 3, 12, 18, 14))
	_root.add_child(box)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(180, 180)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_theme_stylebox_override("panel", HellTheme.make_panel(Color(0.05, 0.03, 0.05), HellTheme.COL_EMBER, 3, 10, 4, 4))
	hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_rect.custom_minimum_size = Vector2(170, 170)
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(_portrait_rect)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hbox.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_PASS
	vbox.add_child(top_row)

	_speaker_lbl = HellTheme.make_label("Narrator", 24, HellTheme.COL_EMBER)
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_speaker_lbl)

	_next_btn = Button.new()
	_next_btn.text = "Next >"
	HellTheme.style_button(_next_btn, HellTheme.COL_GOLD, Color(0.20, 0.09, 0.11))
	_next_btn.pressed.connect(_advance)
	top_row.add_child(_next_btn)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip >>"
	HellTheme.style_button(_skip_btn, HellTheme.COL_IRON, Color(0.14, 0.09, 0.12))
	_skip_btn.pressed.connect(_finish)
	top_row.add_child(_skip_btn)

	_text_lbl = RichTextLabel.new()
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_lbl.bbcode_enabled = false
	_text_lbl.fit_content = false
	_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_lbl.add_theme_font_size_override("normal_font_size", 20)
	_text_lbl.add_theme_color_override("default_color", HellTheme.COL_TEXT)
	vbox.add_child(_text_lbl)

	_hint_lbl = HellTheme.make_label("[Click Anywhere / Space / Enter to Continue]", 14, HellTheme.COL_TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_hint_lbl)

	dimmer.gui_input.connect(_on_gui_input)
	box.gui_input.connect(_on_gui_input)


func play_cutscene(cutscene_id: String, force: bool = false) -> bool:
	if cutscene_id == "" or not GameData.CUTSCENES.has(cutscene_id):
		return false
	if not force and GameState.seen_cutscenes.has(cutscene_id):
		return false
	GameState.seen_cutscenes[cutscene_id] = true
	GameState.save_game()
	_lines = GameData.CUTSCENES[cutscene_id]
	_index = 0
	visible = true
	_show_line()
	return true


func _show_line() -> void:
	if _index >= _lines.size():
		_finish()
		return
	var entry: Dictionary = _lines[_index]
	var speaker: String = entry.get("speaker", "Narrator")
	_speaker_lbl.text = speaker
	if speaker.begins_with("Valkra"):
		_speaker_lbl.add_theme_color_override("font_color", HellTheme.COL_CRIMSON_BRIGHT)
	elif speaker == "Socia":
		_speaker_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.45))
	elif speaker == "Neil":
		_speaker_lbl.add_theme_color_override("font_color", HellTheme.COL_EMBER)
	else:
		_speaker_lbl.add_theme_color_override("font_color", HellTheme.COL_TEXT_DIM)

	var p_path: String = entry.get("portrait", "")
	if p_path != "" and ResourceLoader.exists(p_path):
		_portrait_rect.texture = load(p_path)
		_portrait_frame.visible = true
	else:
		_portrait_frame.visible = false

	_full_text = entry.get("text", "")
	_shown_chars = 0.0
	_text_lbl.text = ""
	_typing = true
	_next_btn.text = "Finish >" if _index == _lines.size() - 1 else "Next >"
	AudioManager.play_sfx("ui_click", 0.08, -4.0)


var _talk_time: float = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_talk_time += delta
	if _portrait_frame.visible:
		if _typing:
			var bob := absf(sin(_talk_time * 18.0)) * 4.5
			_portrait_rect.position.y = -bob
		else:
			var breath := sin(_talk_time * 2.8) * 1.5
			_portrait_rect.position.y = breath
	if not _typing:
		return
	_shown_chars += delta * 62.0
	var count := mini(int(_shown_chars), _full_text.length())
	_text_lbl.text = _full_text.substr(0, count)
	if count >= _full_text.length():
		_typing = false


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if _typing:
		_typing = false
		_text_lbl.text = _full_text
		return
	_index += 1
	_show_line()


func _finish() -> void:
	visible = false
	_typing = false
	cutscene_finished.emit()
