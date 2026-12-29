class_name CollectionFilter
extends RefCounted

const ALL_FILTER: int = -1
const MANA_MAX_BUCKET: int = 7
const DEFAULT_PAGE_SIZE: int = 8


static func matches_mana_bucket(mana_cost: int, mana_bucket: int) -> bool:
	if mana_bucket == ALL_FILTER:
		return true
	if mana_bucket >= MANA_MAX_BUCKET:
		return mana_cost >= MANA_MAX_BUCKET
	return mana_cost == mana_bucket


static func filter_creatures(
	list: Array[CardDefinition],
	school: int,
	mana_bucket: int,
	query: String
) -> Array[CardDefinition]:
	var result: Array[CardDefinition] = []
	var q: String = query.strip_edges().to_lower()

	for def: CardDefinition in list:
		if def == null:
			continue
		if school != ALL_FILTER and int(def.school) != school:
			continue
		if not matches_mana_bucket(def.mana_cost, mana_bucket):
			continue
		if q != "" and not _matches_creature_query(def, q):
			continue
		result.append(def)

	result.sort_custom(func(a: CardDefinition, b: CardDefinition) -> bool:
		if a.mana_cost != b.mana_cost:
			return a.mana_cost < b.mana_cost
		return a.id < b.id
	)
	return result


static func filter_spells(
	list: Array[SpellDefinition],
	school: int,
	effect_type: int,
	mana_bucket: int,
	query: String
) -> Array[SpellDefinition]:
	var result: Array[SpellDefinition] = []
	var q: String = query.strip_edges().to_lower()

	for sp: SpellDefinition in list:
		if sp == null:
			continue
		if school != ALL_FILTER and int(sp.school) != school:
			continue
		if effect_type != ALL_FILTER and int(sp.effect_type) != effect_type:
			continue
		if not matches_mana_bucket(sp.mana_cost, mana_bucket):
			continue
		if q != "" and not _matches_spell_query(sp, q):
			continue
		result.append(sp)

	result.sort_custom(func(a: SpellDefinition, b: SpellDefinition) -> bool:
		if a.mana_cost != b.mana_cost:
			return a.mana_cost < b.mana_cost
		return a.id < b.id
	)
	return result


static func filter_characters(
	list: Array[CharacterDefinition],
	mode: String,
	query: String,
	story_flags: Dictionary = {},
	story_choices: Dictionary = {},
	defeated_bosses: Array[String] = [],
	unlocked_lore_ids: Array[String] = []
) -> Array[CharacterDefinition]:
	var result: Array[CharacterDefinition] = []
	var norm_mode: String = mode.strip_edges().to_lower()
	var q: String = query.strip_edges().to_lower()

	for ch: CharacterDefinition in list:
		if ch == null or not ch.collection_visible:
			continue
		if norm_mode == "boss" or norm_mode == "bosses":
			if ch.role != "boss" and ch.boss_id == "":
				continue
		elif norm_mode == "met":
			var is_defeated: bool = ch.boss_id != "" and defeated_bosses.has(ch.boss_id)
			var chrono: Dictionary = LoreEvaluator.build_chronology(
				ch,
				story_flags,
				story_choices,
				defeated_bosses,
				unlocked_lore_ids
			)
			var unlocked_entries: Array = chrono.get("entries", []) as Array
			if not is_defeated and unlocked_entries.is_empty():
				continue
		if q != "" and not _matches_character_query(ch, q):
			continue
		result.append(ch)

	result.sort_custom(func(a: CharacterDefinition, b: CharacterDefinition) -> bool:
		return a.id < b.id
	)
	return result


static func paginate(items: Array, page: int, page_size: int = DEFAULT_PAGE_SIZE) -> Dictionary:
	var safe_size: int = page_size if page_size > 0 else DEFAULT_PAGE_SIZE
	var total_items: int = items.size()
	var total_pages: int = 1 if total_items <= 0 else maxi(1, int(ceili(float(total_items) / float(safe_size))))
	var clamped_page: int = clampi(page, 1, total_pages)
	var start_idx: int = (clamped_page - 1) * safe_size
	var end_idx: int = mini(start_idx + safe_size, total_items)
	var page_items: Array = items.slice(start_idx, end_idx) if total_items > 0 else []

	return {
		"items": page_items,
		"page": clamped_page,
		"total_pages": total_pages,
		"total_items": total_items,
		"page_size": safe_size
	}


static func _tr_lower(key: String) -> String:
	if key == "":
		return ""
	return String(TranslationServer.translate(key)).to_lower()


static func _matches_creature_query(def: CardDefinition, q: String) -> bool:
	if def.id.to_lower().contains(q):
		return true
	if _tr_lower(def.name_key).contains(q):
		return true
	if _tr_lower(def.desc_key).contains(q):
		return true
	if _tr_lower(SchoolMeta.get_name_key(def.school)).contains(q):
		return true
	for tag: String in TraitRegistry.collect_def_tags(def):
		if tag.to_lower().contains(q):
			return true
		if _tr_lower(TraitRegistry.get_name_key(tag)).contains(q):
			return true
	return false


static func _matches_spell_query(sp: SpellDefinition, q: String) -> bool:
	if sp.id.to_lower().contains(q):
		return true
	if _tr_lower(sp.name_key).contains(q):
		return true
	if _tr_lower(sp.desc_key).contains(q):
		return true
	if _tr_lower(SchoolMeta.get_name_key(sp.school)).contains(q):
		return true
	return false


static func _matches_character_query(ch: CharacterDefinition, q: String) -> bool:
	if ch.id.to_lower().contains(q):
		return true
	if ch.role.to_lower().contains(q):
		return true
	if _tr_lower(ch.name_key).contains(q):
		return true
	if _tr_lower(ch.title_key).contains(q):
		return true
	return false
