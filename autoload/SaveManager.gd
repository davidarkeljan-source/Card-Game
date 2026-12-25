extends Node

const SAVE_PATH: String = "user://savegame.json"
const TMP_PATH: String = "user://savegame.tmp"
const BAK_PATH: String = "user://savegame.bak"
const CURRENT_VERSION: int = 1
const MIN_DECK_SIZE: int = 20
const MAX_DECK_SIZE: int = 25
const MAX_COPIES_PER_CREATURE: int = 2
const DEFAULT_ENV_ID: String = "ENV_WRATH_ARENA"
const SUPPORTED_LOCALES: Array[String] = ["ru", "en", "fr"]
const STARTER_CREATURE_IDS: Array[String] = ["CARD_01", "CARD_11", "CARD_12", "CARD_17", "CARD_22"]

const LEGACY_CREATURE_IDS: Dictionary = {
	"Бес": "CARD_01",
	"IMP": "CARD_01",
	"Собиратель": "CARD_17",
	"Купец": "CARD_17",
	"COLLECTOR": "CARD_17",
	"Страж": "CARD_12",
	"GUARD": "CARD_12",
	"Храмовник": "CARD_11",
	"TEMPLAR": "CARD_11",
	"Пожиратель": "CARD_22",
	"DEVOURER": "CARD_22",
	"Берсерк": "CARD_09",
	"BERSERKER": "CARD_09"
}

const LEGACY_ENV_IDS: Dictionary = {
	"Арена Гнева": "ENV_WRATH_ARENA",
	"Жар Крылышек": "ENV_WING_HEAT",
	"ENV_WINGS_HEAT": "ENV_WING_HEAT"
}

var gold: int = 100
var locale: String = "ru"
var owned_creatures: Dictionary = {}
var unlocked_env_ids: Array[String] = []
var equipped_env_id: String = DEFAULT_ENV_ID
var defeated_bosses: Array[String] = []
var story_flags: Dictionary = {}


func _ready() -> void:
	if not load_game():
		reset_to_new_game()
		save_game()
	TranslationServer.set_locale(locale)


func set_locale(new_locale: String) -> void:
	if SUPPORTED_LOCALES.has(new_locale):
		locale = new_locale
		TranslationServer.set_locale(locale)
		save_game()
		
func ensure_creature_entry(creature_id: String) -> Dictionary:
	if not owned_creatures.has(creature_id):
		GameData.ensure_loaded()
		var def: CardDefinition = GameData.get_creature(creature_id)
		var def_spell: String = def.default_spell_id if def != null else ""
		var unlocked_sp: Array[String] = []
		if def_spell != "":
			unlocked_sp.append(def_spell)
		var is_starter: bool = get_starter_creature_ids().has(creature_id)
		owned_creatures[creature_id] = {
			"unlocked": is_starter,
			"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0,
			"equipped_spell_id": def_spell,
			"unlocked_spells": unlocked_sp,
			"spell_level": 1
		}
	return owned_creatures[creature_id] as Dictionary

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


func _normalize_creature_id(raw_id: String) -> String:
	return str(LEGACY_CREATURE_IDS.get(raw_id, raw_id))


func _normalize_env_id(raw_id: String) -> String:
	return str(LEGACY_ENV_IDS.get(raw_id, raw_id))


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
		var is_starter: bool = starters.has(cid_str)
		owned_creatures[cid_str] = {
			"unlocked": is_starter,
			"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0,
			"equipped_spell_id": def.default_spell_id if def != null else "",
			"unlocked_spells": unlocked_sp,
			"spell_level": 1
		}
	unlocked_env_ids = [start_env]
	equipped_env_id = start_env
	defeated_bosses.clear()
	story_flags.clear()


func get_deck_copies(creature_id: String) -> int:
	if not owned_creatures.has(creature_id):
		return 0
	var entry: Dictionary = owned_creatures[creature_id]
	if not bool(entry.get("unlocked", false)):
		return 0
	return clampi(int(entry.get("deck_copies", MAX_COPIES_PER_CREATURE)), 0, MAX_COPIES_PER_CREATURE)


func get_active_deck_size() -> int:
	var total: int = 0
	for cid in owned_creatures.keys():
		total += get_deck_copies(str(cid))
	return total


func set_deck_copies(creature_id: String, copies: int) -> bool:
	if not owned_creatures.has(creature_id):
		return false
	var entry: Dictionary = owned_creatures[creature_id]
	if not bool(entry.get("unlocked", false)):
		return false
	var clamped: int = clampi(copies, 0, MAX_COPIES_PER_CREATURE)
	entry["deck_copies"] = clamped
	save_game()
	return true


func build_player_deck() -> Array[CardDefinition]:
	GameData.ensure_loaded()
	var deck: Array[CardDefinition] = []
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var entry: Dictionary = owned_creatures.get(cid_str, {})
		if not bool(entry.get("unlocked", false)):
			continue
		var copies: int = get_deck_copies(cid_str)
		var base_def: CardDefinition = GameData.get_creature(cid_str)
		if base_def == null or copies <= 0:
			continue
		for copy_idx in range(copies):
			if deck.size() >= MAX_DECK_SIZE:
				return deck
			deck.append(_make_custom_card_def(base_def, entry))

	if deck.is_empty():
		var starters: Array[String] = get_starter_creature_ids()
		for cid in starters:
			var base_def: CardDefinition = GameData.get_creature(cid)
			if base_def == null:
				continue
			var entry: Dictionary = owned_creatures.get(cid, {})
			for copy_idx in range(MAX_COPIES_PER_CREATURE):
				if deck.size() >= MAX_DECK_SIZE:
					return deck
				deck.append(_make_custom_card_def(base_def, entry))
	return deck


func _make_custom_card_def(base_def: CardDefinition, entry: Dictionary) -> CardDefinition:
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
	return custom_def


func snapshot() -> Dictionary:
	return {
		"save_version": CURRENT_VERSION,
		"gold": gold,
		"locale": locale,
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
	var saved_locale: String = str(data.get("locale", "ru"))
	locale = saved_locale if SUPPORTED_LOCALES.has(saved_locale) else "ru"

	var raw_equipped_env: String = _normalize_env_id(str(data.get("equipped_env_id", fallback_env)))
	equipped_env_id = raw_equipped_env if GameData.environments.has(raw_equipped_env) else fallback_env

	unlocked_env_ids.clear()
	for eid in data.get("unlocked_env_ids", [fallback_env]):
		var eid_str: String = _normalize_env_id(str(eid))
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
		var raw_cid_str: String = str(cid)
		var cid_str: String = _normalize_creature_id(raw_cid_str)
		if not GameData.creatures.has(cid_str):
			continue
		if raw_cid_str != cid_str and owned_creatures.has(cid_str):
			continue
		var e: Dictionary = raw_creatures[cid]
		var is_unl: bool = bool(e.get("unlocked", false))
		var sp_list: Array[String] = []
		for sid in e.get("unlocked_spells", []):
			sp_list.append(str(sid))
		owned_creatures[cid_str] = {
			"unlocked": is_unl,
			"deck_copies": clampi(int(e.get("deck_copies", MAX_COPIES_PER_CREATURE if is_unl else 0)), 0, MAX_COPIES_PER_CREATURE),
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
			var is_starter: bool = starters.has(cid_str)
			owned_creatures[cid_str] = {
				"unlocked": is_starter,
				"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0,
				"equipped_spell_id": def.default_spell_id if def != null else "",
				"unlocked_spells": unlocked_sp,
				"spell_level": 1
			}
	return true


func save_game() -> bool:
	var text: String = JSON.stringify(snapshot(), "\t")
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("SaveManager: failed to open tmp file (%d)" % FileAccess.get_open_error())
		return false
	f.store_string(text)
	f.close()

	var verify_text: String = FileAccess.get_file_as_string(TMP_PATH)
	var json := JSON.new()
	if json.parse(verify_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_warning("SaveManager: tmp file verification failed")
		return false

	var abs_save: String = ProjectSettings.globalize_path(SAVE_PATH)
	var abs_tmp: String = ProjectSettings.globalize_path(TMP_PATH)
	var abs_bak: String = ProjectSettings.globalize_path(BAK_PATH)

	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BAK_PATH):
			var rm_err: Error = DirAccess.remove_absolute(abs_bak)
			if rm_err != OK:
				push_warning("SaveManager: failed to remove old backup (%d)" % rm_err)
				return false
		var bak_err: Error = DirAccess.rename_absolute(abs_save, abs_bak)
		if bak_err != OK:
			push_warning("SaveManager: failed to rotate save to backup (%d)" % bak_err)
			return false

	var move_err: Error = DirAccess.rename_absolute(abs_tmp, abs_save)
	if move_err != OK:
		push_warning("SaveManager: failed to commit tmp save (%d)" % move_err)
		if not FileAccess.file_exists(SAVE_PATH) and FileAccess.file_exists(BAK_PATH):
			DirAccess.rename_absolute(abs_bak, abs_save)
		return false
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
