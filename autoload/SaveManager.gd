extends Node

const SAVE_PATH: String = "user://savegame.json"
const TMP_PATH: String = "user://savegame.tmp"
const BAK_PATH: String = "user://savegame.bak"
const CURRENT_VERSION: int = 1
const MIN_DECK_SIZE: int = 10
const MAX_DECK_SIZE: int = 30
const MAX_COPIES_PER_CREATURE: int = 2
const STARTER_CREATURE_IDS: Array[String] = ["IMP", "COLLECTOR", "GUARD", "TEMPLAR", "DEVOURER"]
const SUPPORTED_LOCALES: Array[String] = ["ru", "en", "fr"]

const LEGACY_CREATURE_MAP: Dictionary = {
	"Бес": "IMP",
	"Собиратель": "COLLECTOR",
	"Купец": "COLLECTOR",
	"Страж": "GUARD",
	"Храмовник": "TEMPLAR",
	"Пожиратель": "DEVOURER",
	"Берсерк": "BERSERKER"
}

const LEGACY_ENV_MAP: Dictionary = {
	"Арена Гнева": "ENV_WRATH_ARENA",
	"Жар Крылышек": "ENV_WING_HEAT",
	"ENV_WINGS_HEAT": "ENV_WING_HEAT"
}

var gold: int = 100
var locale: String = "ru"
var owned_creatures: Dictionary = {}
var unlocked_env_ids: Array[String] = []
var equipped_env_id: String = "ENV_WRATH_ARENA"
var defeated_bosses: Array[String] = []
var story_flags: Dictionary = {}


func _ready() -> void:
	if not load_game():
		reset_to_new_game()
		save_game()


func reset_to_new_game() -> void:
	GameData.ensure_loaded()
	gold = 100
	locale = "ru"
	TranslationServer.set_locale(locale)
	owned_creatures.clear()
	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		var def: CardDefinition = GameData.creatures[cid]
		var is_starter: bool = STARTER_CREATURE_IDS.has(cid_str)
		var unlocked_sp: Array[String] = []
		if def.default_spell_id != "":
			unlocked_sp.append(def.default_spell_id)
		owned_creatures[cid_str] = {
			"unlocked": is_starter,
			"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0,
			"equipped_spell_id": def.default_spell_id,
			"unlocked_spells": unlocked_sp,
			"spell_level": 1
		}
	unlocked_env_ids = ["ENV_WRATH_ARENA"]
	equipped_env_id = "ENV_WRATH_ARENA"
	defeated_bosses.clear()
	story_flags.clear()


func set_locale(new_locale: String) -> void:
	var short_code: String = new_locale.substr(0, 2).to_lower()
	if not SUPPORTED_LOCALES.has(short_code):
		short_code = "ru"
	locale = short_code
	TranslationServer.set_locale(locale)
	save_game()


func get_deck_copies(creature_id: String) -> int:
	if not owned_creatures.has(creature_id):
		return 0
	var entry: Dictionary = owned_creatures[creature_id]
	if not bool(entry.get("unlocked", false)):
		return 0
	return clampi(int(entry.get("deck_copies", 0)), 0, MAX_COPIES_PER_CREATURE)


func get_active_deck_size() -> int:
	var total: int = 0
	for cid in owned_creatures.keys():
		var cid_str: String = str(cid)
		if GameData.get_creature(cid_str) == null:
			continue
		total += get_deck_copies(cid_str)
	return total


func set_deck_copies(creature_id: String, copies: int) -> bool:
	GameData.ensure_loaded()
	if not owned_creatures.has(creature_id) or GameData.get_creature(creature_id) == null:
		return false
	var entry: Dictionary = owned_creatures[creature_id]
	if not bool(entry.get("unlocked", false)):
		return false

	var clamped: int = clampi(copies, 0, MAX_COPIES_PER_CREATURE)
	var current: int = get_deck_copies(creature_id)
	var new_total: int = get_active_deck_size() - current + clamped
	if new_total < MIN_DECK_SIZE or new_total > MAX_DECK_SIZE:
		return false

	entry["deck_copies"] = clamped
	save_game()
	return true


func build_player_deck() -> Array[CardDefinition]:
	GameData.ensure_loaded()
	_ensure_valid_deck_counts()

	var deck: Array[CardDefinition] = []
	for cid in owned_creatures.keys():
		var cid_str: String = str(cid)
		var base_def: CardDefinition = GameData.get_creature(cid_str)
		if base_def == null:
			continue
		var entry: Dictionary = owned_creatures[cid_str]
		if not bool(entry.get("unlocked", false)):
			continue
		var copies: int = clampi(int(entry.get("deck_copies", 0)), 0, MAX_COPIES_PER_CREATURE)
		for _i in range(copies):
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


func _ensure_valid_deck_counts() -> void:
	if get_active_deck_size() >= MIN_DECK_SIZE:
		return
	for cid in owned_creatures.keys():
		var cid_str: String = str(cid)
		if GameData.get_creature(cid_str) == null:
			continue
		var entry: Dictionary = owned_creatures[cid_str]
		if not bool(entry.get("unlocked", false)):
			entry["deck_copies"] = 0
			continue
		var cur: int = clampi(int(entry.get("deck_copies", 0)), 0, MAX_COPIES_PER_CREATURE)
		while cur < MAX_COPIES_PER_CREATURE and get_active_deck_size() < MIN_DECK_SIZE:
			cur += 1
			entry["deck_copies"] = cur


func _normalize_creature_id(raw_id: String) -> String:
	return str(LEGACY_CREATURE_MAP.get(raw_id, raw_id))


func _normalize_env_id(raw_id: String) -> String:
	return str(LEGACY_ENV_MAP.get(raw_id, raw_id))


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
	gold = int(data.get("gold", 100))
	var saved_locale: String = str(data.get("locale", "ru")).substr(0, 2).to_lower()
	locale = saved_locale if SUPPORTED_LOCALES.has(saved_locale) else "ru"
	TranslationServer.set_locale(locale)

	equipped_env_id = _normalize_env_id(str(data.get("equipped_env_id", "ENV_WRATH_ARENA")))
	unlocked_env_ids.clear()
	for eid in data.get("unlocked_env_ids", ["ENV_WRATH_ARENA"]):
		var norm_env: String = _normalize_env_id(str(eid))
		if not unlocked_env_ids.has(norm_env):
			unlocked_env_ids.append(norm_env)
	if unlocked_env_ids.is_empty():
		unlocked_env_ids.append("ENV_WRATH_ARENA")

	defeated_bosses.clear()
	for bid in data.get("defeated_bosses", []):
		defeated_bosses.append(str(bid))
	story_flags = data.get("story_flags", {}).duplicate(true)

	owned_creatures.clear()
	var raw_creatures: Dictionary = data.get("owned_creatures", {})
	for raw_cid in raw_creatures.keys():
		var cid: String = _normalize_creature_id(str(raw_cid))
		var e: Dictionary = raw_creatures[raw_cid]
		var is_unlocked: bool = bool(e.get("unlocked", false))
		var default_copies: int = MAX_COPIES_PER_CREATURE if is_unlocked else 0
		var copies: int = clampi(int(e.get("deck_copies", default_copies)), 0, MAX_COPIES_PER_CREATURE) if is_unlocked else 0
		var sp_list: Array[String] = []
		for sid in e.get("unlocked_spells", []):
			sp_list.append(str(sid))
		owned_creatures[cid] = {
			"unlocked": is_unlocked,
			"deck_copies": copies,
			"equipped_spell_id": str(e.get("equipped_spell_id", "")),
			"unlocked_spells": sp_list,
			"spell_level": int(e.get("spell_level", 1))
		}

	for cid in GameData.creatures.keys():
		var cid_str: String = str(cid)
		if not owned_creatures.has(cid_str):
			var def: CardDefinition = GameData.creatures[cid]
			var is_starter: bool = STARTER_CREATURE_IDS.has(cid_str)
			var unlocked_sp: Array[String] = []
			if def.default_spell_id != "":
				unlocked_sp.append(def.default_spell_id)
			owned_creatures[cid_str] = {
				"unlocked": is_starter,
				"deck_copies": MAX_COPIES_PER_CREATURE if is_starter else 0,
				"equipped_spell_id": def.default_spell_id,
				"unlocked_spells": unlocked_sp,
				"spell_level": 1
			}

	_ensure_valid_deck_counts()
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
