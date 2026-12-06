extends Node
## Persistent game state, save/load, STR/AGI/INT/VIT stat allocation, mission grades, equipment, base building, and raids.

signal state_changed

const SAVE_PATH := "user://hellish_ambitions_save.json"

var level: int = 1
var xp: int = 0
var hc: int = 0  # Hell Credits

# Allocatable RPG Stats (+3 points per Level Up!)
var stat_str: int = 5  # Physical Attack Power
var stat_agi: int = 5  # Dodge Chance + Critical Chance
var stat_int: int = 5  # Magic Attack (Hellfire/Bombs/Assist) + Magic Defense
var stat_vit: int = 5  # Max HP + Heal potency
var unspent_stat_points: int = 0

var materials: Dictionary = {}
var completed_missions: Dictionary = {}  # mission_id -> true
var mission_grades: Dictionary = {}      # mission_id -> "F".."SSS"
var seen_cutscenes: Dictionary = {}

var socia_joined: bool = false
var layer2_unlocked: bool = false
var recruited_npcs: Dictionary = {}  # npc_id -> true

# Layer 2 Equipment & Bombs
var owned_weapons: Array = ["bare_fists"]
var owned_armors: Array = ["torn_jeans"]
var equipped_weapon: String = "bare_fists"
var equipped_armor: String = "torn_jeans"

var bomb_inventory: Dictionary = {}  # bomb_id -> count
var equipped_bomb: String = "scrap_frag"

# Layer 2 Base Builder
var buildings: Dictionary = {
	"sanctuary_hq": 1,
	"weapons_foundry": 0,
	"armor_workshop": 0,
	"alchemy_lab": 0,
	"bomb_workshop": 0,
	"spiked_barricade": 0,
	"watchtower": 0
}

# Raid system
var raid_threat: int = 0  # 0..100
var raids_defended: int = 0

# Runtime navigation handoff
var active_mission_id: String = "1-1"
var active_is_raid: bool = false


func _ready() -> void:
	if has_save():
		load_game()


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func new_game() -> void:
	level = 1
	xp = 0
	hc = 0
	stat_str = 5
	stat_agi = 5
	stat_int = 5
	stat_vit = 5
	unspent_stat_points = 0
	materials = {}
	completed_missions = {}
	mission_grades = {}
	seen_cutscenes = {}
	socia_joined = false
	layer2_unlocked = false
	recruited_npcs = {}
	owned_weapons = ["bare_fists"]
	owned_armors = ["torn_jeans"]
	equipped_weapon = "bare_fists"
	equipped_armor = "torn_jeans"
	bomb_inventory = {}
	equipped_bomb = "scrap_frag"
	buildings = {
		"sanctuary_hq": 1,
		"weapons_foundry": 0,
		"armor_workshop": 0,
		"alchemy_lab": 0,
		"bomb_workshop": 0,
		"spiked_barricade": 0,
		"watchtower": 0
	}
	raid_threat = 0
	raids_defended = 0
	active_mission_id = "1-1"
	active_is_raid = false
	save_game()
	state_changed.emit()


func save_game() -> void:
	var payload := {
		"level": level,
		"xp": xp,
		"hc": hc,
		"stat_str": stat_str,
		"stat_agi": stat_agi,
		"stat_int": stat_int,
		"stat_vit": stat_vit,
		"unspent_stat_points": unspent_stat_points,
		"materials": materials,
		"completed_missions": completed_missions,
		"mission_grades": mission_grades,
		"seen_cutscenes": seen_cutscenes,
		"socia_joined": socia_joined,
		"layer2_unlocked": layer2_unlocked,
		"recruited_npcs": recruited_npcs,
		"owned_weapons": owned_weapons,
		"owned_armors": owned_armors,
		"equipped_weapon": equipped_weapon,
		"equipped_armor": equipped_armor,
		"bomb_inventory": bomb_inventory,
		"equipped_bomb": equipped_bomb,
		"buildings": buildings,
		"raid_threat": raid_threat,
		"raids_defended": raids_defended
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	hc = int(d.get("hc", 0))
	stat_str = int(d.get("stat_str", 5))
	stat_agi = int(d.get("stat_agi", 5))
	stat_int = int(d.get("stat_int", 5))
	stat_vit = int(d.get("stat_vit", 5))
	unspent_stat_points = int(d.get("unspent_stat_points", 0))
	materials = d.get("materials", {})
	completed_missions = d.get("completed_missions", {})
	mission_grades = d.get("mission_grades", {})
	seen_cutscenes = d.get("seen_cutscenes", {})
	socia_joined = bool(d.get("socia_joined", false))
	layer2_unlocked = bool(d.get("layer2_unlocked", false))
	recruited_npcs = d.get("recruited_npcs", {})
	owned_weapons = d.get("owned_weapons", ["bare_fists"])
	owned_armors = d.get("owned_armors", ["torn_jeans"])
	equipped_weapon = str(d.get("equipped_weapon", "bare_fists"))
	equipped_armor = str(d.get("equipped_armor", "torn_jeans"))
	bomb_inventory = d.get("bomb_inventory", {})
	equipped_bomb = str(d.get("equipped_bomb", "scrap_frag"))
	var saved_b: Dictionary = d.get("buildings", {})
	for k in buildings.keys():
		if saved_b.has(k):
			buildings[k] = int(saved_b[k])
	raid_threat = int(d.get("raid_threat", 0))
	raids_defended = int(d.get("raids_defended", 0))
	state_changed.emit()
	return true


# ---------------- STATS & PROGRESSION ----------------

func xp_for_level(lv: int) -> int:
	return 95 + (lv - 1) * 65 + int(pow(max(0, lv - 1), 1.38) * 24.0)


func xp_for_next_level() -> int:
	return xp_for_level(level)


func allocate_stat(stat_key: String) -> bool:
	if unspent_stat_points <= 0:
		return false
	match stat_key:
		"str":
			stat_str += 1
		"agi":
			stat_agi += 1
		"int":
			stat_int += 1
		"vit":
			stat_vit += 1
		_:
			return false
	unspent_stat_points -= 1
	AudioManager.play_sfx("ui_click", 0.05)
	save_game()
	state_changed.emit()
	return true


func get_max_hp() -> int:
	var armor := GameData.get_armor(equipped_armor)
	var hq_bonus := int(buildings.get("sanctuary_hq", 1)) * 25
	return 80 + stat_vit * 18 + (level - 1) * 8 + int(armor.get("hp", 0)) + (hq_bonus if layer2_unlocked else 0)


func get_attack() -> int:
	var weapon := GameData.get_weapon(equipped_weapon)
	return 6 + stat_str * 3 + (level - 1) * 1 + int(weapon.get("atk", 0))


func get_defense() -> int:
	var armor := GameData.get_armor(equipped_armor)
	return 2 + int(level / 2) + int(stat_vit / 3) + int(armor.get("def", 0))


func get_magic_attack() -> int:
	return 8 + stat_int * 3 + (level - 1) * 1


func get_magic_mult() -> float:
	return 1.0 + float(stat_int - 5) * 0.05


func get_magic_defense() -> int:
	return 2 + stat_int * 2


func get_dodge_chance() -> float:
	return clampf(0.02 + float(stat_agi) * 0.015, 0.02, 0.45)


func get_crit_chance() -> float:
	var weapon := GameData.get_weapon(equipped_weapon)
	return clampf(0.04 + float(stat_agi) * 0.015 + float(weapon.get("crit", 0.0)), 0.04, 0.75)


func get_crit_multiplier() -> float:
	var weapon := GameData.get_weapon(equipped_weapon)
	return 1.50 + float(max(0, stat_agi - 5)) * 0.03 + float(weapon.get("crit_mult", 0.0))


func get_heal_amount() -> int:
	var lab_lv := int(buildings.get("alchemy_lab", 0))
	var mult := 1.0 + float(lab_lv) * 0.32 + float(max(0, stat_int - 5)) * 0.03
	return int(float(get_max_hp()) * 0.32 * mult)


func get_heal_cooldown() -> float:
	var lab_lv := int(buildings.get("alchemy_lab", 0))
	return maxf(5.5, 9.5 - float(lab_lv) * 1.1)


func get_base_defense_rating() -> int:
	var total := 0
	for b in GameData.BUILDINGS:
		var bid: String = b["id"]
		var lv := int(buildings.get(bid, 0))
		total += lv * int(b["defense_per_lv"])
	return total


func add_xp(amount: int) -> int:
	xp += amount
	var levels_gained := 0
	while xp >= xp_for_next_level():
		xp -= xp_for_next_level()
		level += 1
		unspent_stat_points += 3
		levels_gained += 1
	if levels_gained > 0:
		AudioManager.play_sfx("level_up", 0.02)
	save_game()
	state_changed.emit()
	return levels_gained


func add_hc(amount: int) -> void:
	hc += amount
	state_changed.emit()


func add_material(mat_id: String, count: int = 1) -> void:
	materials[mat_id] = int(materials.get(mat_id, 0)) + count
	state_changed.emit()


func get_material_count(mat_id: String) -> int:
	return int(materials.get(mat_id, 0))


func can_afford(cost_hc: int, cost_mats: Dictionary) -> bool:
	if hc < cost_hc:
		return false
	for mat_id in cost_mats.keys():
		if get_material_count(mat_id) < int(cost_mats[mat_id]):
			return false
	return true


func spend_cost(cost_hc: int, cost_mats: Dictionary) -> bool:
	if not can_afford(cost_hc, cost_mats):
		return false
	hc -= cost_hc
	for mat_id in cost_mats.keys():
		materials[mat_id] = max(0, get_material_count(mat_id) - int(cost_mats[mat_id]))
	save_game()
	state_changed.emit()
	return true


# ---------------- MISSIONS ----------------

func is_mission_unlocked(mission_id: String) -> bool:
	if not GameData.mission_by_id.has(mission_id):
		return false
	var m: Dictionary = GameData.mission_by_id[mission_id]
	var req: String = m.get("unlock_req", "")
	if req == "":
		return true
	return completed_missions.has(req)


func is_mission_completed(mission_id: String) -> bool:
	return completed_missions.has(mission_id)


func get_mission_grade(mission_id: String) -> String:
	return str(mission_grades.get(mission_id, ""))


func complete_mission(mission_id: String, grade: String = "C") -> Dictionary:
	var summary := {"first_clear": false, "socia_unlocked": false, "layer2_unlocked": false, "npc_recruited": ""}
	if not completed_missions.has(mission_id):
		summary["first_clear"] = true
	completed_missions[mission_id] = true

	var prev_grade := get_mission_grade(mission_id)
	if prev_grade == "" or GameData.is_grade_better(grade, prev_grade):
		mission_grades[mission_id] = grade

	if mission_id == "1-5" and not socia_joined:
		socia_joined = true
		summary["socia_unlocked"] = true

	if mission_id == "1-25" and not layer2_unlocked:
		layer2_unlocked = true
		summary["layer2_unlocked"] = true

	if GameData.mission_by_id.has(mission_id):
		var m: Dictionary = GameData.mission_by_id[mission_id]
		var npc_id: String = m.get("recruit_npc", "")
		if npc_id != "" and not recruited_npcs.has(npc_id):
			recruited_npcs[npc_id] = true
			summary["npc_recruited"] = npc_id
		if int(m["layer"]) == 2:
			raid_threat = mini(100, raid_threat + 25)

	save_game()
	state_changed.emit()
	return summary


func complete_raid() -> void:
	raids_defended += 1
	raid_threat = 0
	save_game()
	state_changed.emit()


# ---------------- BASE BUILDING, GEAR & BOMBS ----------------

func get_building_upgrade_cost(building_id: String) -> Dictionary:
	var b := GameData.get_building(building_id)
	if b.is_empty():
		return {"hc": 999999, "mats": {}}
	var cur_lv := int(buildings.get(building_id, 0))
	var mult := cur_lv + 1
	var mats_scaled := {}
	for k in b["base_mats"].keys():
		mats_scaled[k] = int(b["base_mats"][k]) * mult
	return {"hc": int(b["base_hc"]) * mult, "mats": mats_scaled}


func can_build_or_upgrade(building_id: String) -> Dictionary:
	var b := GameData.get_building(building_id)
	if b.is_empty():
		return {"ok": false, "reason": "Unknown structure"}
	var cur_lv := int(buildings.get(building_id, 0))
	if cur_lv >= int(b["max_level"]):
		return {"ok": false, "reason": "Max Level"}
	var req_npc: String = b.get("npc", "")
	if req_npc != "" and not recruited_npcs.has(req_npc):
		var npc_info: Dictionary = GameData.NPCS[req_npc]
		return {"ok": false, "reason": "Recruit %s (%s)" % [npc_info["name"], npc_info["sidequest_id"]]}
	var cost := get_building_upgrade_cost(building_id)
	if not can_afford(int(cost["hc"]), cost["mats"]):
		return {"ok": false, "reason": "Need HC / Mats"}
	return {"ok": true, "reason": "Ready"}


func build_or_upgrade(building_id: String) -> bool:
	var check := can_build_or_upgrade(building_id)
	if not bool(check["ok"]):
		return false
	var cost := get_building_upgrade_cost(building_id)
	if not spend_cost(int(cost["hc"]), cost["mats"]):
		return false
	buildings[building_id] = int(buildings.get(building_id, 0)) + 1
	AudioManager.play_sfx("build_structure", 0.04)
	save_game()
	state_changed.emit()
	return true


func craft_weapon(weapon_id: String) -> bool:
	if weapon_id in owned_weapons:
		return false
	var w := GameData.get_weapon(weapon_id)
	var req_b: String = w.get("req_building", "")
	if req_b != "" and int(buildings.get(req_b, 0)) < int(w.get("req_level", 1)):
		return false
	if not spend_cost(int(w["cost_hc"]), w["cost_mats"]):
		return false
	owned_weapons.append(weapon_id)
	equipped_weapon = weapon_id
	AudioManager.play_sfx("build_structure", 0.05)
	save_game()
	state_changed.emit()
	return true


func craft_armor(armor_id: String) -> bool:
	if armor_id in owned_armors:
		return false
	var a := GameData.get_armor(armor_id)
	var req_b: String = a.get("req_building", "")
	if req_b != "" and int(buildings.get(req_b, 0)) < int(a.get("req_level", 1)):
		return false
	if not spend_cost(int(a["cost_hc"]), a["cost_mats"]):
		return false
	owned_armors.append(armor_id)
	equipped_armor = armor_id
	AudioManager.play_sfx("build_structure", 0.05)
	save_game()
	state_changed.emit()
	return true


func equip_weapon(weapon_id: String) -> void:
	if weapon_id in owned_weapons:
		equipped_weapon = weapon_id
		save_game()
		state_changed.emit()


func equip_armor(armor_id: String) -> void:
	if armor_id in owned_armors:
		equipped_armor = armor_id
		save_game()
		state_changed.emit()


func craft_bomb(bomb_id: String, batch: int = 3) -> bool:
	var b := GameData.get_bomb(bomb_id)
	if int(buildings.get("bomb_workshop", 0)) < int(b.get("req_level", 1)):
		return false
	if not spend_cost(int(b["cost_hc"]), b["cost_mats"]):
		return false
	bomb_inventory[bomb_id] = int(bomb_inventory.get(bomb_id, 0)) + batch
	equipped_bomb = bomb_id
	AudioManager.play_sfx("coin_hc", 0.05)
	save_game()
	state_changed.emit()
	return true


func get_bomb_count(bomb_id: String = "") -> int:
	var id := equipped_bomb if bomb_id == "" else bomb_id
	return int(bomb_inventory.get(id, 0))


func consume_equipped_bomb() -> bool:
	if get_bomb_count(equipped_bomb) <= 0:
		return false
	bomb_inventory[equipped_bomb] = max(0, int(bomb_inventory[equipped_bomb]) - 1)
	save_game()
	state_changed.emit()
	return true
