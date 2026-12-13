class_name TraitRegistry
extends RefCounted

const TRAITS: Dictionary = {
	"taunt": {
		"short_key": "TAG_SHORT_TAUNT",
		"card_key": "TAG_CARD_TAUNT",
		"name_key": "TAG_TAUNT",
		"desc_key": "TAG_DESC_TAUNT",
		"param": 0
	},
	"divine_shield": {
		"short_key": "TAG_SHORT_SHIELD",
		"card_key": "TAG_CARD_SHIELD",
		"name_key": "TAG_DIVINE_SHIELD",
		"desc_key": "TAG_DESC_DIVINE_SHIELD",
		"param": 0
	},
	"lifesteal": {
		"short_key": "TAG_SHORT_LIFESTEAL",
		"card_key": "TAG_CARD_LIFESTEAL",
		"name_key": "TAG_LIFESTEAL",
		"desc_key": "TAG_DESC_LIFESTEAL",
		"param": 0
	},
	"spell_lifesteal": {
		"short_key": "TAG_SHORT_SPELL_LIFESTEAL",
		"card_key": "TAG_CARD_SPELL_LIFESTEAL",
		"name_key": "TAG_SPELL_LIFESTEAL",
		"desc_key": "TAG_DESC_SPELL_LIFESTEAL",
		"param": 0
	},
	"deathrattle_draw": {
		"short_key": "TAG_SHORT_DEATHRATTLE",
		"card_key": "TAG_CARD_DEATHRATTLE",
		"name_key": "TAG_DEATHRATTLE_DRAW",
		"desc_key": "TAG_DESC_DEATHRATTLE_DRAW",
		"param": 1
	},
	"poisonous": {
		"short_key": "TAG_SHORT_POISONOUS",
		"card_key": "TAG_CARD_POISONOUS",
		"name_key": "TAG_POISONOUS",
		"desc_key": "TAG_DESC_POISONOUS",
		"param": 0
	},
	"spell_poisonous": {
		"short_key": "TAG_SHORT_SPELL_POISONOUS",
		"card_key": "TAG_CARD_SPELL_POISONOUS",
		"name_key": "TAG_SPELL_POISONOUS",
		"desc_key": "TAG_DESC_SPELL_POISONOUS",
		"param": 0
	},
	"rush": {
		"short_key": "TAG_SHORT_RUSH",
		"card_key": "TAG_CARD_RUSH",
		"name_key": "TAG_RUSH",
		"desc_key": "TAG_DESC_RUSH",
		"param": 0
	},
	"rush_attack": {
		"short_key": "TAG_SHORT_RUSH",
		"card_key": "TAG_CARD_RUSH",
		"name_key": "TAG_RUSH",
		"desc_key": "TAG_DESC_RUSH",
		"param": 0
	},
	"charge": {
		"short_key": "TAG_SHORT_CHARGE",
		"card_key": "TAG_CARD_CHARGE",
		"name_key": "TAG_CHARGE",
		"desc_key": "TAG_DESC_CHARGE",
		"param": 0
	},
	"spell_rush": {
		"short_key": "TAG_SHORT_SPELL_RUSH",
		"card_key": "TAG_CARD_SPELL_RUSH",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_SPELL_RUSH",
		"param": 0
	},
	"rush_spell": {
		"short_key": "TAG_SHORT_SPELL_RUSH",
		"card_key": "TAG_CARD_SPELL_RUSH",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_SPELL_RUSH",
		"param": 0
	},
	"quickcast": {
		"short_key": "TAG_SHORT_SPELL_RUSH",
		"card_key": "TAG_CARD_SPELL_RUSH",
		"name_key": "TAG_SPELL_RUSH",
		"desc_key": "TAG_DESC_SPELL_RUSH",
		"param": 0
	},
	"windfury": {
		"short_key": "TAG_SHORT_WINDFURY",
		"card_key": "TAG_CARD_WINDFURY",
		"name_key": "TAG_WINDFURY",
		"desc_key": "TAG_DESC_WINDFURY",
		"param": 2
	},
	"stealth": {
		"short_key": "TAG_SHORT_STEALTH",
		"card_key": "TAG_CARD_STEALTH",
		"name_key": "TAG_STEALTH",
		"desc_key": "TAG_DESC_STEALTH",
		"param": 0
	},
	"reborn": {
		"short_key": "TAG_SHORT_REBORN",
		"card_key": "TAG_CARD_REBORN",
		"name_key": "TAG_REBORN",
		"desc_key": "TAG_DESC_REBORN",
		"param": 0
	},
	"phoenix_rebirth": {
		"short_key": "TAG_SHORT_REBORN",
		"card_key": "TAG_CARD_REBORN",
		"name_key": "TAG_REBORN",
		"desc_key": "TAG_DESC_REBORN",
		"param": 0
	},
	"elusive": {
		"short_key": "TAG_SHORT_ELUSIVE",
		"card_key": "TAG_CARD_ELUSIVE",
		"name_key": "TAG_ELUSIVE",
		"desc_key": "TAG_DESC_ELUSIVE",
		"param": 0
	},
	"cleave": {
		"short_key": "TAG_SHORT_CLEAVE",
		"card_key": "TAG_CARD_CLEAVE",
		"name_key": "TAG_CLEAVE",
		"desc_key": "TAG_DESC_CLEAVE",
		"param": 0
	},
	"frenzy": {
		"short_key": "TAG_SHORT_FRENZY",
		"card_key": "TAG_CARD_FRENZY",
		"name_key": "TAG_FRENZY",
		"desc_key": "TAG_DESC_FRENZY",
		"param": 2
	},
	"overheal": {
		"short_key": "TAG_SHORT_OVERHEAL",
		"card_key": "TAG_CARD_OVERHEAL",
		"name_key": "TAG_OVERHEAL",
		"desc_key": "TAG_DESC_OVERHEAL",
		"param": 1
	},
	"overkill": {
		"short_key": "TAG_SHORT_OVERKILL",
		"card_key": "TAG_CARD_OVERKILL",
		"name_key": "TAG_OVERKILL",
		"desc_key": "TAG_DESC_OVERKILL",
		"param": 0
	},
	"honorable_kill": {
		"short_key": "TAG_SHORT_HONORABLE_KILL",
		"card_key": "TAG_CARD_HONORABLE_KILL",
		"name_key": "TAG_HONORABLE_KILL",
		"desc_key": "TAG_DESC_HONORABLE_KILL",
		"param": 1
	},
	"dormant_2": {
		"short_key": "TAG_SHORT_DORMANT",
		"card_key": "TAG_CARD_DORMANT",
		"name_key": "TAG_DORMANT",
		"desc_key": "TAG_DESC_DORMANT",
		"param": 2
	},
	"combo": {
		"short_key": "TAG_SHORT_COMBO",
		"card_key": "TAG_CARD_COMBO",
		"name_key": "TAG_COMBO",
		"desc_key": "TAG_DESC_COMBO",
		"param": 1
	},
	"finale": {
		"short_key": "TAG_SHORT_FINALE",
		"card_key": "TAG_CARD_FINALE",
		"name_key": "TAG_FINALE",
		"desc_key": "TAG_DESC_FINALE",
		"param": 1
	},
	"overload_1": {
		"short_key": "TAG_SHORT_OVERLOAD",
		"card_key": "TAG_CARD_OVERLOAD",
		"name_key": "TAG_OVERLOAD",
		"desc_key": "TAG_DESC_OVERLOAD",
		"param": 1
	},
	"manathirst_4": {
		"short_key": "TAG_SHORT_MANATHIRST",
		"card_key": "TAG_CARD_MANATHIRST",
		"name_key": "TAG_MANATHIRST",
		"desc_key": "TAG_DESC_MANATHIRST",
		"param": 4
	},
	"infuse_2": {
		"short_key": "TAG_SHORT_INFUSE",
		"card_key": "TAG_CARD_INFUSE",
		"name_key": "TAG_INFUSE",
		"desc_key": "TAG_DESC_INFUSE",
		"param": 2
	},
	"corrupt": {
		"short_key": "TAG_SHORT_CORRUPT",
		"card_key": "TAG_CARD_CORRUPT",
		"name_key": "TAG_CORRUPT",
		"desc_key": "TAG_DESC_CORRUPT",
		"param": 1
	},
	"magnetic": {
		"short_key": "TAG_SHORT_MAGNETIC",
		"card_key": "TAG_CARD_MAGNETIC",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_ABSORB",
		"param": 1
	},
	"gluttony_absorb": {
		"short_key": "TAG_SHORT_MAGNETIC",
		"card_key": "TAG_CARD_MAGNETIC",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_ABSORB",
		"param": 1
	},
	"lucifer_absorb": {
		"short_key": "TAG_SHORT_MAGNETIC",
		"card_key": "TAG_CARD_MAGNETIC",
		"name_key": "TAG_MAGNETIC",
		"desc_key": "TAG_DESC_ABSORB",
		"param": 1
	},
	"abyssal_curse": {
		"short_key": "TAG_SHORT_CURSE",
		"card_key": "TAG_CARD_CURSE",
		"name_key": "TAG_CURSE",
		"desc_key": "TAG_DESC_CURSE",
		"param": 2
	},
	"abyssal_curse_token": {
		"short_key": "TAG_SHORT_CURSE",
		"card_key": "TAG_CARD_CURSE",
		"name_key": "TAG_CURSE",
		"desc_key": "TAG_DESC_CURSE",
		"param": 2
	}
}


static func get_trait_info(trait_id: String) -> Dictionary:
	var clean_id: String = trait_id.replace(":", "_")
	if TRAITS.has(clean_id):
		return TRAITS[clean_id]
	var base_prefix: String = _extract_prefix(clean_id)
	if TRAITS.has(base_prefix):
		return TRAITS[base_prefix]
	for key in TRAITS.keys():
		var key_str: String = str(key)
		if key_str == base_prefix or key_str.begins_with(base_prefix + "_"):
			return TRAITS[key_str]
	return {}


static func get_short_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("short_key", ""))


static func get_card_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("card_key", ""))


static func get_name_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("name_key", ""))


static func get_desc_key(trait_id: String) -> String:
	var info: Dictionary = get_trait_info(trait_id)
	return str(info.get("desc_key", ""))


static func get_trait_param(trait_id: String) -> int:
	var normalized: String = trait_id.replace(":", "_")
	var parts: PackedStringArray = normalized.split("_")
	if parts.size() >= 2 and parts[parts.size() - 1].is_valid_int():
		return int(parts[parts.size() - 1])
	var info: Dictionary = get_trait_info(normalized)
	return int(info.get("param", 0))


static func has_family(tags: Array[String], family_prefix: String) -> bool:
	for t in tags:
		var norm: String = t.replace(":", "_")
		if norm == family_prefix or norm.begins_with(family_prefix + "_"):
			return true
	return false


static func get_family_param(tags: Array[String], family_prefix: String) -> int:
	for t in tags:
		var norm: String = t.replace(":", "_")
		if norm == family_prefix or norm.begins_with(family_prefix + "_"):
			return get_trait_param(norm)
	return 0


static func collect_unit_tags(inst: CardInstance) -> Array[String]:
	var result: Array[String] = []
	if inst == null:
		return result

	if inst.creature_def != null:
		for raw_t in inst.creature_def.tags:
			var t: String = str(raw_t)
			if t == "divine_shield" and not inst.has_divine_shield:
				continue
			if t == "stealth" and "has_stealth" in inst and not bool(inst.get("has_stealth")):
				continue
			if not result.has(t):
				result.append(t)

	if "active_tags" in inst:
		var dyn_tags: Variant = inst.get("active_tags")
		if dyn_tags is Array:
			for raw_d in dyn_tags:
				var dt: String = str(raw_d)
				if dt == "divine_shield" and not inst.has_divine_shield:
					continue
				if dt == "stealth" and "has_stealth" in inst and not bool(inst.get("has_stealth")):
					continue
				if not result.has(dt):
					result.append(dt)

	if inst.has_divine_shield and not result.has("divine_shield"):
		result.append("divine_shield")

	if "has_stealth" in inst and bool(inst.get("has_stealth")) and not result.has("stealth"):
		result.append("stealth")

	if "runtime_meta" in inst:
		var meta: Variant = inst.get("runtime_meta")
		if meta is Dictionary and bool((meta as Dictionary).get("is_curse", false)):
			if not result.has("abyssal_curse"):
				result.append("abyssal_curse")

	return result


static func format_card_trait_lines(tags: Array[String], inst: CardInstance = null) -> Array[String]:
	var lines: Array[String] = []
	var infuse_prog: int = int(inst.get("infuse_progress")) if (inst != null and "infuse_progress" in inst) else 0
	var dormant_left: int = int(inst.get("dormant_turns_left")) if (inst != null and "dormant_turns_left" in inst) else 0

	for t in tags:
		var ck: String = get_card_key(t)
		var param: int = get_trait_param(t)
		var base: String = _extract_prefix(t.replace(":", "_"))
		var param_str: String = str(param)
		if base == "infuse" and param > 0:
			param_str = "%d/%d" % [infuse_prog, param]
		elif base == "dormant" and dormant_left > 0:
			param_str = str(dormant_left)

		var line: String = ""
		if ck != "":
			var translated: String = TranslationServer.translate(ck)
			if translated != ck:
				line = _apply_param_placeholders(translated, param_str)
		if line == "":
			var dk: String = get_desc_key(t)
			if dk != "":
				var desc_tr: String = TranslationServer.translate(dk)
				if desc_tr != dk:
					line = _apply_param_placeholders(desc_tr, param_str)
		if line == "":
			line = t
		if not lines.has(line):
			lines.append(line)
	return lines


static func format_slot_badges(tags: Array[String], inst: CardInstance = null) -> Array[String]:
	var badges: Array[String] = []
	var infuse_prog: int = int(inst.get("infuse_progress")) if (inst != null and "infuse_progress" in inst) else 0
	var dormant_left: int = int(inst.get("dormant_turns_left")) if (inst != null and "dormant_turns_left" in inst) else 0

	for t in tags:
		var sk: String = get_short_key(t)
		var param: int = get_trait_param(t)
		var base: String = _extract_prefix(t.replace(":", "_"))
		var param_str: String = str(param)
		if base == "infuse" and param > 0:
			param_str = "%d/%d" % [infuse_prog, param]
		elif base == "dormant" and dormant_left > 0:
			param_str = str(dormant_left)

		var badge: String = ""
		if sk != "":
			var translated: String = TranslationServer.translate(sk)
			if translated != sk:
				badge = _apply_param_placeholders(translated, param_str)
		if badge == "":
			badge = t
		if not badges.has(badge):
			badges.append(badge)
	return badges


static func format_short_badges(tags: Array[String]) -> Array[String]:
	return format_slot_badges(tags, null)


static func format_full_descriptions(tags: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for t in tags:
		var dk: String = get_desc_key(t)
		var param_str: String = str(get_trait_param(t))
		if dk != "":
			var translated: String = TranslationServer.translate(dk)
			if translated != dk:
				result.append(_apply_param_placeholders(translated, param_str))
			else:
				result.append(t)
		else:
			result.append(t)
	return result


static func _apply_param_placeholders(template: String, param_str: String) -> String:
	var out: String = template
	while out.contains("%s"):
		var pos: int = out.find("%s")
		out = out.substr(0, pos) + param_str + out.substr(pos + 2)
	return out


static func _extract_prefix(trait_id: String) -> String:
	var idx: int = trait_id.rfind("_")
	if idx > 0 and trait_id.substr(idx + 1).is_valid_int():
		return trait_id.substr(0, idx)
	return trait_id
