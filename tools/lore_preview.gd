@tool
extends EditorScript


func _run() -> void:
	GameData.ensure_loaded()
	var chars: Array[CharacterDefinition] = []
	for cid in GameData.characters.keys():
		var ch: CharacterDefinition = GameData.get_character(str(cid))
		if ch != null:
			chars.append(ch)

	var issues: Array[String] = LoreEvaluator.validate_graph(chars)
	print("=== Lore Graph Issues (%d) ===" % issues.size())
	for issue in issues:
		push_warning(issue)
		print(" - ", issue)

	for ch in chars:
		var recap: Array[LoreEntry] = LoreEvaluator.build_character_recap(
			ch,
			SaveManager.story_flags if SaveManager != null else {},
			SaveManager.story_choices if SaveManager != null else {},
			SaveManager.defeated_bosses if SaveManager != null else [],
			SaveManager.unlocked_lore_ids if SaveManager != null else []
		)
		print("=== %s (%d entries) ===" % [ch.id, recap.size()])
		for entry in recap:
			print("  [%d p=%d] %s -> %s" % [entry.order, entry.priority, entry.id, tr(entry.text_key)])
