extends Node

const SAVE_PATH: String = "user://savegame.json"
const TMP_PATH: String = "user://savegame.tmp"
const BAK_PATH: String = "user://savegame.bak"
const CURRENT_VERSION: int = 1
const MAX_DECK_SIZE: int = 25
const DEFAULT_ENV_ID: String = "ENV_WRATH_ARENA"

var gold: int = 100
var owned_creatures: Dictionary = {}
var unlocked_env_ids: Array[String] = []
var equipped_env_id: String = DEFAULT_ENV_ID
var defeated_bosses: Array[String] = []
var story_flags: Dictionary = {}


func _ready() -> void:
	if not load_game():
		reset_to_new_game()
		save_game()


func get_starter_creature_ids() -> Array[String]:
	GameData.ensure_loaded()
	var starters: Array[String] = []
	for cid in GameData.creatures.keys():
		var def: CardDefinition = GameData.creatures[cid]
		if def != null and def.unlock_cost <= 0:
			starters.append(str(cid))
	if starters.is_empty():
		for cid in GameData.creatures.keys():
			starters.append(str(cid))
			if starters.size() >= 3:
				break
	return starters


func _resolve_default_env_id() -> String:
	GameData.ensure_loaded()
	if GameData.environments.has(DEFAULT_ENV_ID):
		return DEFAULT_ENV_ID
	if not GameData.environments.is_empty():
		return str(GameData.environments.keys()[0])
	return DEFAULT_ENV_ID


func reset_to_new_game() -> void:
	GameData.ensure_loaded()
	var starters: Array[String] = get_starter_creature_ids()
	var start_env: String = _resolve_default_env_id()
	gold = 100
	owned_creatures.clear()
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var def: CardDefinition = GameData.creatures[cid]
		var unlocked_sp: Array[String] = []
		if def != null and def.default_spell_id != "":
			unlocked_sp.append(def.default_spell_id)
		owned_creatures[cid_str] = {
			"unlocked": starters.has(cid_str),
			"equipped_spell_id": def.default_spell_id if def != null else "",
			"unlocked_spells": unlocked_sp,
			"spell_level": 1
		}
	unlocked_env_ids = [start_env]
	equipped_env_id = start_env
	defeated_bosses.clear()
	story_flags.clear()


func build_player_deck() -> Array[CardDefinition]:
	GameData.ensure_loaded()
	var unlocked_ids: Array[String] = []
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var entry: Dictionary = owned_creatures.get(cid_str, {})
		if bool(entry.get("unlocked", false)):
			unlocked_ids.append(cid_str)

	if unlocked_ids.is_empty():
		unlocked_ids = get_starter_creature_ids()

	var copies_per_unit: int = 2 if unlocked_ids.size() <= 12 else 1
	var deck: Array[CardDefinition] = []
	for cid in unlocked_ids:
		var entry: Dictionary = owned_creatures.get(cid, {})
		var base_def: CardDefinition = GameData.get_creature(cid)
		if base_def == null:
			continue
		for copy_idx in range(copies_per_unit):
			if deck.size() >= MAX_DECK_SIZE:
				return deck
			var custom_def := CardDefinition.new()
			custom_def.id = base_def.id
			custom_def.name_key = base_def.name_key
			custom_def.desc_key = base_def.desc_key
			custom_def.school = base_def.school
			custom_def.mana_cost = base_def.mana_cost
			custom_def.attack = base_def.attack
			custom_def.health = base_def.health
			custom_def.unlock_cost = base_def.unlock_cost
			custom_def.tags = base_def.tags.duplicate()
			custom_def.default_spell_id = str(entry.get("equipped_spell_id", base_def.default_spell_id))
			custom_def.alt_spell_ids = base_def.alt_spell_ids.duplicate()
			custom_def.ability_ids = base_def.ability_ids.duplicate()
			custom_def.bound_spell_level = int(entry.get("spell_level", 1))
			deck.append(custom_def)
	return deck


func snapshot() -> Dictionary:
	return {
		"save_version": CURRENT_VERSION,
		"gold": gold,
		"owned_creatures": owned_creatures.duplicate(true),
		"unlocked_env_ids": unlocked_env_ids.duplicate(),
		"equipped_env_id": equipped_env_id,
		"defeated_bosses": defeated_bosses.duplicate(),
		"story_flags": story_flags.duplicate(true)
	}


func restore(data: Dictionary) -> bool:
	var version: int = int(data.get("save_version", 0))
	if version != CURRENT_VERSION:
		return false

	GameData.ensure_loaded()
	var starters: Array[String] = get_starter_creature_ids()
	var fallback_env: String = _resolve_default_env_id()

	gold = int(data.get("gold", 100))
	equipped_env_id = str(data.get("equipped_env_id", fallback_env))
	if not GameData.environments.has(equipped_env_id):
		equipped_env_id = fallback_env

	unlocked_env_ids.clear()
	for eid in data.get("unlocked_env_ids", [fallback_env]):
		var eid_str: String = str(eid)
		if GameData.environments.has(eid_str) and not unlocked_env_ids.has(eid_str):
			unlocked_env_ids.append(eid_str)
	if unlocked_env_ids.is_empty():
		unlocked_env_ids.append(fallback_env)

	defeated_bosses.clear()
	for bid in data.get("defeated_bosses", []):
		defeated_bosses.append(str(bid))
	story_flags = data.get("story_flags", {}).duplicate(true)

	owned_creatures.clear()
	var raw_creatures: Dictionary = data.get("owned_creatures", {})
	for cid in raw_creatures.keys():
		var cid_str: String = str(cid)
		if not GameData.creatures.has(cid_str):
			continue
		var e: Dictionary = raw_creatures[cid]
		var sp_list: Array[String] = []
		for sid in e.get("unlocked_spells", []):
			sp_list.append(str(sid))
		owned_creatures[cid_str] = {
			"unlocked": bool(e.get("unlocked", false)),
			"equipped_spell_id": str(e.get("equipped_spell_id", "")),
			"unlocked_spells": sp_list,
			"spell_level": int(e.get("spell_level", 1))
		}

	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		if not owned_creatures.has(cid_str):
			var def: CardDefinition = GameData.creatures[cid]
			var unlocked_sp: Array[String] = []
			if def != null and def.default_spell_id != "":
				unlocked_sp.append(def.default_spell_id)
			owned_creatures[cid_str] = {
				"unlocked": starters.has(cid_str),
				"equipped_spell_id": def.default_spell_id if def != null else "",
				"unlocked_spells": unlocked_sp,
				"spell_level": 1
			}
	return true


func save_game() -> bool:
	var text: String = JSON.stringify(snapshot(), "\t")
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()

	var verify_text: String = FileAccess.get_file_as_string(TMP_PATH)
	var json := JSON.new()
	if json.parse(verify_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false

	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BAK_PATH):
			DirAccess.remove_absolute(BAK_PATH)
		DirAccess.rename_absolute(SAVE_PATH, BAK_PATH)
	DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
	return true


func _try_load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text: String = FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return false
	return restore(json.data as Dictionary)


func load_game() -> bool:
	if _try_load_file(SAVE_PATH):
		return true
	if _try_load_file(BAK_PATH):
		save_game()
		return true
	return false
