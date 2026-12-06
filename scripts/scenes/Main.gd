extends Node
## Root scene orchestrator for Hellish Ambitions.

var _current_scene: Node = null
var _dialogue_overlay: DialogueOverlay


func _ready() -> void:
	_dialogue_overlay = DialogueOverlay.new()
	_dialogue_overlay.name = "DialogueOverlay"
	add_child(_dialogue_overlay)
	_dialogue_overlay.cutscene_finished.connect(_on_cutscene_finished)
	_show_title()


func _swap_scene(scene_path: String) -> Node:
	if _current_scene != null:
		_current_scene.queue_free()
		_current_scene = null
	var packed: PackedScene = load(scene_path)
	var inst := packed.instantiate()
	add_child(inst)
	_current_scene = inst
	return inst


func _show_title() -> void:
	var s := _swap_scene("res://scenes/TitleScene.tscn")
	s.start_new_game.connect(func():
		GameState.new_game()
		_start_combat("1-1", false)
	)
	s.continue_game.connect(_show_world_map)


func _show_world_map() -> void:
	var s := _swap_scene("res://scenes/WorldMapScene.tscn")
	s.launch_mission.connect(_start_combat)
	s.open_base_builder.connect(_show_base_builder)
	s.back_to_title.connect(_show_title)


func _show_base_builder() -> void:
	var s := _swap_scene("res://scenes/BaseBuilderScene.tscn")
	s.back_to_map.connect(_show_world_map)
	s.launch_raid.connect(func(): _start_combat("raid", true))


func _start_combat(mission_id: String, is_raid: bool) -> void:
	GameState.active_mission_id = mission_id
	GameState.active_is_raid = is_raid
	var s := _swap_scene("res://scenes/CombatScene.tscn")
	s.return_to_map.connect(func(open_base: bool):
		if open_base and GameState.layer2_unlocked:
			_show_base_builder()
		else:
			_show_world_map()
	)
	s.request_cutscene.connect(func(cs_id: String):
		if not _dialogue_overlay.play_cutscene(cs_id):
			_on_cutscene_finished()
	)


func _on_cutscene_finished() -> void:
	if _current_scene != null and _current_scene.has_method("on_cutscene_completed"):
		_current_scene.call("on_cutscene_completed")
