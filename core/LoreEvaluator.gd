class_name LoreEvaluator
extends RefCounted


static func is_entry_unlocked(
	entry: LoreEntry,
	story_flags: Dictionary,
	story_choices: Dictionary,
	defeated_bosses: Array[String],
	unlocked_lore_ids: Array[String]
) -> bool:
	if entry == null:
		return false
	for flag_name in entry.required_flags:
		if not bool(story_flags.get(flag_name, false)):
			return false
	for choice_group in entry.required_choices.keys():
		var expected: String = str(entry.required_choices[choice_group])
		var actual: String = str(story_choices.get(choice_group, ""))
		if actual != expected:
			return false
	for boss_id in entry.required_defeated_bosses:
		if not defeated_bosses.has(boss_id):
			return false
	for lore_id in entry.required_lore_ids:
		if not unlocked_lore_ids.has(lore_id):
			return false
	return true


static func build_character_recap(
	char_def: CharacterDefinition,
	story_flags: Dictionary,
	story_choices: Dictionary,
	defeated_bosses: Array[String],
	unlocked_lore_ids: Array[String]
) -> Array[LoreEntry]:
	var result: Array[LoreEntry] = []
	if char_def == null:
		return result

	var best_by_group: Dictionary = {}
	var ungrouped: Array[LoreEntry] = []

	for entry in char_def.lore_entries:
		if not is_entry_unlocked(entry, story_flags, story_choices, defeated_bosses, unlocked_lore_ids):
			continue
		if entry.group == "":
			ungrouped.append(entry)
			continue
		if not best_by_group.has(entry.group):
			best_by_group[entry.group] = entry
		else:
			var prev: LoreEntry = best_by_group[entry.group] as LoreEntry
			if entry.priority > prev.priority or (entry.priority == prev.priority and entry.order > prev.order):
				best_by_group[entry.group] = entry

	for grp_key in best_by_group.keys():
		result.append(best_by_group[grp_key] as LoreEntry)
	for entry in ungrouped:
		result.append(entry)

	_sort_entries(result)
	return result


static func build_chronology(
	char_def: CharacterDefinition,
	story_flags: Dictionary,
	story_choices: Dictionary,
	defeated_bosses: Array[String],
	unlocked_lore_ids: Array[String]
) -> Dictionary:
	var unlocked: Array[LoreEntry] = []
	var hidden_count: int = 0
	if char_def == null:
		return {
			"entries": unlocked,
			"hidden_count": 0,
			"total_count": 0
		}

	for entry in char_def.lore_entries:
		if is_entry_unlocked(entry, story_flags, story_choices, defeated_bosses, unlocked_lore_ids):
			unlocked.append(entry)
		else:
			hidden_count += 1

	_sort_entries(unlocked)
	return {
		"entries": unlocked,
		"hidden_count": hidden_count,
		"total_count": char_def.lore_entries.size()
	}


static func _sort_entries(entries: Array[LoreEntry]) -> void:
	entries.sort_custom(func(a: LoreEntry, b: LoreEntry) -> bool:
		if a.order != b.order:
			return a.order < b.order
		return a.id < b.id
	)

static func validate_graph(characters: Array[CharacterDefinition]) -> Array[String]:
	var issues: Array[String] = []
	var known_ids: Dictionary = {}
	var deps_by_id: Dictionary = {}

	for ch in characters:
		if ch == null:
			continue
		for entry in ch.lore_entries:
			if entry == null:
				continue
			known_ids[entry.id] = true
			deps_by_id[entry.id] = entry.required_lore_ids.duplicate()

	for entry_id in deps_by_id.keys():
		var reqs: Array = deps_by_id[entry_id] as Array
		for req_id in reqs:
			var req_str: String = str(req_id)
			if not known_ids.has(req_str):
				issues.append("Missing lore dependency '%s' referenced by '%s'" % [req_str, str(entry_id)])

	# 0 = unvisited, 1 = visiting, 2 = visited
	var state: Dictionary = {}
	for entry_id in deps_by_id.keys():
		if int(state.get(entry_id, 0)) == 0:
			_dfs_cycle_check(str(entry_id), deps_by_id, state, issues)

	return issues


static func _dfs_cycle_check(
	node_id: String,
	deps_by_id: Dictionary,
	state: Dictionary,
	issues: Array[String]
) -> void:
	state[node_id] = 1
	var reqs: Array = deps_by_id.get(node_id, []) as Array
	for req_id in reqs:
		var req_str: String = str(req_id)
		if not deps_by_id.has(req_str):
			continue
		var req_state: int = int(state.get(req_str, 0))
		if req_state == 1:
			issues.append("Cycle in lore dependencies involving '%s' -> '%s'" % [node_id, req_str])
		elif req_state == 0:
			_dfs_cycle_check(req_str, deps_by_id, state, issues)
	state[node_id] = 2
