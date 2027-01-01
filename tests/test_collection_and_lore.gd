extends GutTest


func test_collection_filter_mana_and_school() -> void:
	GameData.ensure_loaded()
	var all_cards: Array[CardDefinition] = []
	for cid in GameData.creatures.keys():
		var cdef: CardDefinition = GameData.get_creature(str(cid))
		if cdef != null:
			all_cards.append(cdef)

	assert_gt(all_cards.size(), 0, "В GameData есть существа для фильтрации")
	var sample: CardDefinition = all_cards[0]
	var filtered: Array[CardDefinition] = CollectionFilter.filter_creatures(
		all_cards,
		int(sample.school),
		sample.mana_cost,
		""
	)
	assert_gt(filtered.size(), 0, "Фильтр по мане и школе возвращает хотя бы образец")
	for cdef in filtered:
		assert_true(CollectionFilter.matches_mana_bucket(cdef.mana_cost, sample.mana_cost), "Совпадает корзина маны")
		assert_eq(cdef.school, sample.school, "Совпадает школа магии")


func test_deck_copy_limits_in_save_manager() -> void:
	GameData.ensure_loaded()
	var prev_snap: Dictionary = SaveManager.snapshot()

	assert_eq(SaveManager.MIN_DECK_SIZE, 20, "Минимальный размер колоды 20")
	assert_eq(SaveManager.MAX_DECK_SIZE, 25, "Максимальный размер колоды 25")
	assert_eq(SaveManager.MAX_COPIES_PER_CREATURE, 2, "Максимум 2 копии одной карты")

	var first_id: String = str(GameData.creatures.keys()[0])
	SaveManager.set_deck_copies(first_id, 5)
	var entry: Dictionary = SaveManager.owned_creatures.get(first_id, {}) as Dictionary
	assert_eq(int(entry.get("deck_copies", 0)), SaveManager.MAX_COPIES_PER_CREATURE, "Количество копий ограничено MAX_COPIES_PER_CREATURE (2)")

	SaveManager.restore(prev_snap)
	SaveManager.save_game()


func test_lore_evaluator_unlock_and_unread_tracking() -> void:
	GameData.ensure_loaded()
	var prev_snap: Dictionary = SaveManager.snapshot()

	SaveManager.story_flags.clear()
	SaveManager.story_choices.clear()
	SaveManager.defeated_bosses.clear()
	SaveManager.unlocked_lore_ids.clear()
	SaveManager.unread_lore_char_ids.clear()

	var char_id: String = "BOSS_CHICKEN_LORD"
	var entry_id: String = "cl_intro"
	var unlocked_ok: bool = SaveManager.unlock_lore(entry_id, char_id)
	assert_true(unlocked_ok, "unlock_lore() разблокирует новую запись cl_intro")
	assert_true(SaveManager.unread_lore_char_ids.has(char_id), "После разблокировки персонаж попадает в unread_lore_char_ids")

	SaveManager.mark_lore_read(char_id)
	assert_false(SaveManager.unread_lore_char_ids.has(char_id), "После mark_lore_read() персонаж убирается из unread_lore_char_ids")

	var char_def: CharacterDefinition = GameData.get_character(char_id)
	assert_not_null(char_def, "Персонаж BOSS_CHICKEN_LORD загружен из characters.json")
	if char_def != null:
		var recap: Array[LoreEntry] = LoreEvaluator.build_character_recap(
			char_def,
			SaveManager.story_flags,
			SaveManager.story_choices,
			SaveManager.defeated_bosses,
			SaveManager.unlocked_lore_ids
		)
		assert_gt(recap.size(), 0, "Пересказ лора для открытого персонажа содержит записи")
		assert_eq(recap[0].id, entry_id, "Первая запись пересказа соответствует cl_intro")

	SaveManager.restore(prev_snap)
	SaveManager.save_game()

func test_lore_graph_and_deck_slots() -> void:
	GameData.ensure_loaded()
	var prev_snap: Dictionary = SaveManager.snapshot()

	var chars: Array[CharacterDefinition] = []
	for cid in GameData.characters.keys():
		var ch: CharacterDefinition = GameData.get_character(str(cid))
		if ch != null:
			chars.append(ch)

	var issues: Array[String] = LoreEvaluator.validate_graph(chars)
	assert_eq(issues.size(), 0, "Граф сюжета не содержит циклов и битых ссылок")

	var first_id: String = str(GameData.creatures.keys()[0])
	SaveManager.set_deck_copies(first_id, 2)
	assert_true(SaveManager.switch_deck_slot(1), "Переключение на слот колоды 1")
	SaveManager.set_deck_copies(first_id, 0)
	assert_eq(SaveManager.get_deck_copies(first_id), 0, "Слот 1 хранит свои копии")
	assert_true(SaveManager.switch_deck_slot(0), "Возврат на слот колоды 0")
	assert_eq(SaveManager.get_deck_copies(first_id), 2, "Слот 0 сохранил свои копии")

	SaveManager.restore(prev_snap)
	SaveManager.save_game()
