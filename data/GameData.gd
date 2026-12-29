class_name GameData
extends RefCounted

const MAX_BOSS_DECK_SIZE: int = 30

static var _is_loaded: bool = false
static var spells: Dictionary = {}
static var creatures: Dictionary = {}
static var environments: Dictionary = {}
static var bosses: Dictionary = {}
static var boss_order: Array[String] = []
static var characters: Dictionary = {}
static var character_order: Array[String] = []


static func ensure_loaded() -> void:
	if _is_loaded:
		return
	spells.clear()
	creatures.clear()
	environments.clear()
	bosses.clear()
	boss_order.clear()
	characters.clear()
	character_order.clear()
	_load_spells()
	_load_creatures()
	_load_environments()
	_load_bosses()
	_load_characters()
	_is_loaded = true


static func get_spell(spell_id: String) -> SpellDefinition:
	ensure_loaded()
	return spells.get(spell_id, null)


static func get_creature(creature_id: String) -> CardDefinition:
	ensure_loaded()
	return creatures.get(creature_id, null)


static func get_creatures_by_spell(spell_id: String) -> Array[CardDefinition]:
	ensure_loaded()
	var result: Array[CardDefinition] = []
	if spell_id == "":
		return result
	for cid in creatures.keys():
		var def: CardDefinition = creatures[cid] as CardDefinition
		if def != null and def.default_spell_id == spell_id:
			result.append(def)
	result.sort_custom(func(a: CardDefinition, b: CardDefinition) -> bool:
		if a.mana_cost != b.mana_cost:
			return a.mana_cost < b.mana_cost
		return a.id < b.id
	)
	return result


static func get_environment(env_id: String) -> ZoneEffect:
	ensure_loaded()
	var template: ZoneEffect = environments.get(env_id, null)
	return template.clone_runtime() if template != null else null


static func get_boss(boss_id: String) -> BossDefinition:
	ensure_loaded()
	if bosses.has(boss_id):
		return bosses[boss_id]
	if not boss_order.is_empty():
		return bosses[boss_order[0]]
	return null


static func get_character(char_id: String) -> CharacterDefinition:
	ensure_loaded()
	return characters.get(char_id, null)


static func build_boss_deck(boss: BossDefinition) -> Array[CardDefinition]:
	ensure_loaded()
	var deck: Array[CardDefinition] = []
	if boss == null:
		return deck
	for entry in boss.deck_entries:
		var cid: String = str(entry.get("id", ""))
		var count: int = maxi(1, int(entry.get("count", 1)))
		var def: CardDefinition = get_creature(cid)
		if def == null:
			push_warning("GameData.build_boss_deck: неизвестный id существа '%s'" % cid)
			continue
		for i in range(count):
			if deck.size() >= MAX_BOSS_DECK_SIZE:
				return deck
			deck.append(def)
	return deck


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("GameData: не найден файл " + path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		push_error("GameData: ошибка чтения JSON в " + path)
		return {}
	return json.data as Dictionary


static func _parse_school(raw: String) -> CardDefinition.School:
	match raw:
		"DESTRUCTION": return CardDefinition.School.DESTRUCTION
		"WRATH": return CardDefinition.School.WRATH
		"LUST": return CardDefinition.School.LUST
		"GREED": return CardDefinition.School.GREED
		"GLUTTONY": return CardDefinition.School.GLUTTONY
		_: return CardDefinition.School.NONE


static func _load_spells() -> void:
	var root: Dictionary = _read_json("res://data/spells.json")
	for item in root.get("spells", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var s := SpellDefinition.new()
		s.id = str(d.get("id", ""))
		s.name_key = str(d.get("name_key", d.get("name", s.id)))
		s.desc_key = str(d.get("desc_key", ""))
		s.school = _parse_school(str(d.get("school", "NONE")))
		s.mana_cost = int(d.get("mana_cost", 1))
		s.cooldown_turns = int(d.get("cooldown_turns", 2))
		s.base_power = int(d.get("base_power", 1))
		s.escalation_multiplier = float(d.get("escalation_multiplier", 1.5))
		s.max_escalation_turns = int(d.get("max_escalation_turns", 3))
		match str(d.get("target_type", "ENEMY_UNIT")):
			"NONE": s.target_type = SpellDefinition.TargetType.NONE
			"ALLY_UNIT": s.target_type = SpellDefinition.TargetType.ALLY_UNIT
			"ANY_UNIT": s.target_type = SpellDefinition.TargetType.ANY_UNIT
			"ENEMY_HERO": s.target_type = SpellDefinition.TargetType.ENEMY_HERO
			"ALL_ENEMIES": s.target_type = SpellDefinition.TargetType.ALL_ENEMIES
			_: s.target_type = SpellDefinition.TargetType.ENEMY_UNIT
		match str(d.get("effect_type", "DAMAGE")):
			"HEAL_LIFESTEAL": s.effect_type = SpellDefinition.EffectType.HEAL_LIFESTEAL
			"DRAW_CARDS": s.effect_type = SpellDefinition.EffectType.DRAW_CARDS
			"STUN_CONTROL": s.effect_type = SpellDefinition.EffectType.STUN_CONTROL
			"BUFF_STATS": s.effect_type = SpellDefinition.EffectType.BUFF_STATS
			_: s.effect_type = SpellDefinition.EffectType.DAMAGE
		spells[s.id] = s


static func _load_creatures() -> void:
	var root: Dictionary = _read_json("res://data/creatures.json")
	for item in root.get("creatures", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var c := CardDefinition.new()
		c.id = str(d.get("id", ""))
		c.name_key = str(d.get("name_key", c.id))
		c.desc_key = str(d.get("desc_key", ""))
		c.school = _parse_school(str(d.get("school", "NONE")))
		c.mana_cost = int(d.get("mana_cost", 1))
		c.attack = int(d.get("attack", 1))
		c.health = int(d.get("health", 1))
		c.default_spell_id = str(d.get("default_spell_id", ""))
		for t in d.get("tags", []):
			c.tags.append(str(t))
		creatures[c.id] = c


static func _load_environments() -> void:
	var root: Dictionary = _read_json("res://data/environments.json")
	for item in root.get("environments", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var z := ZoneEffect.new()
		z.id = str(d.get("id", ""))
		z.name_key = str(d.get("name_key", z.id))
		z.desc_key = str(d.get("desc_key", ""))
		match str(d.get("condition_type", "DAMAGE_TO_ENEMY_UNITS")):
			"ENEMY_KILLS": z.condition_type = ZoneEffect.ConditionType.ENEMY_KILLS
			"SPELLS_CAST": z.condition_type = ZoneEffect.ConditionType.SPELLS_CAST
			"TURNS_PASSED": z.condition_type = ZoneEffect.ConditionType.TURNS_PASSED
			_: z.condition_type = ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS
		match str(d.get("replace_mode", "FULL_REPLACE")):
			"OWN_HALF_ONLY": z.replace_mode = ZoneEffect.ReplaceMode.OWN_HALF_ONLY
			_: z.replace_mode = ZoneEffect.ReplaceMode.FULL_REPLACE
		z.target_count = int(d.get("target_count", 16))
		z.duration_turns = int(d.get("duration_turns", 3))
		z.effect_id = str(d.get("effect_id", ""))
		z.power = int(d.get("power", 1))
		environments[z.id] = z


static func _load_bosses() -> void:
	var root: Dictionary = _read_json("res://data/bosses.json")
	for item in root.get("bosses", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var b := BossDefinition.new()
		b.id = str(d.get("id", ""))
		b.name_key = str(d.get("name_key", b.id))
		b.desc_key = str(d.get("desc_key", ""))
		b.max_hp = int(d.get("max_hp", 30))
		b.start_env_id = str(d.get("start_env_id", ""))
		b.prepared_env_id = str(d.get("prepared_env_id", ""))
		b.reward_env_id = str(d.get("reward_env_id", ""))
		b.post_victory_dtl = str(d.get("post_victory_dtl", ""))
		b.scene_config_path = str(d.get("scene_config_path", ""))
		for entry in d.get("deck", []):
			if typeof(entry) == TYPE_DICTIONARY:
				b.deck_entries.append((entry as Dictionary).duplicate(true))
		var ev: Dictionary = d.get("events", {})
		b.events = ev.duplicate(true)
		bosses[b.id] = b
		boss_order.append(b.id)


static func _load_characters() -> void:
	var root: Dictionary = _read_json("res://data/characters.json")
	for item in root.get("characters", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item as Dictionary
		var ch := CharacterDefinition.new()
		ch.id = str(d.get("id", ""))
		if ch.id == "":
			continue
		ch.name_key = str(d.get("name_key", ch.id))
		ch.title_key = str(d.get("title_key", ""))
		ch.role = str(d.get("role", ""))
		ch.boss_id = str(d.get("boss_id", ""))
		ch.portrait_path = str(d.get("portrait_path", ""))
		ch.collection_visible = bool(d.get("collection_visible", true))
		for raw_entry in d.get("lore_entries", []):
			if typeof(raw_entry) != TYPE_DICTIONARY:
				continue
			var ed: Dictionary = raw_entry as Dictionary
			var entry := LoreEntry.new()
			entry.id = str(ed.get("id", ""))
			if entry.id == "":
				continue
			entry.order = int(ed.get("order", 0))
			entry.group = str(ed.get("group", ""))
			entry.priority = int(ed.get("priority", 0))
			entry.text_key = str(ed.get("text_key", ""))
			for f in ed.get("required_flags", []):
				entry.required_flags.append(str(f))
			var req_choices_raw: Variant = ed.get("required_choices", {})
			if typeof(req_choices_raw) == TYPE_DICTIONARY:
				var req_choices_dict: Dictionary = req_choices_raw as Dictionary
				for ck in req_choices_dict.keys():
					entry.required_choices[str(ck)] = str(req_choices_dict[ck])
			for bid in ed.get("required_defeated_bosses", []):
				entry.required_defeated_bosses.append(str(bid))
			for lid in ed.get("required_lore_ids", []):
				entry.required_lore_ids.append(str(lid))
			entry.is_spoiler = bool(ed.get("is_spoiler", false))
			ch.lore_entries.append(entry)
		characters[ch.id] = ch
		character_order.append(ch.id)
