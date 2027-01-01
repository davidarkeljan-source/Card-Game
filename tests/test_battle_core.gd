extends GutTest


func _make_test_creature(id: String, cost: int, atk: int, hp: int, spell_id: String = "", tags: Array[String] = []) -> CardDefinition:
	var def := CardDefinition.new()
	def.id = id
	def.mana_cost = cost
	def.attack = atk
	def.health = hp
	def.default_spell_id = spell_id
	def.tags = tags
	return def


func _make_test_spell(id: String, cost: int, cd: int, base_pwr: int, mult: float, eff: SpellDefinition.EffectType = SpellDefinition.EffectType.DAMAGE, tgt: SpellDefinition.TargetType = SpellDefinition.TargetType.ENEMY_UNIT) -> SpellDefinition:
	var spell := SpellDefinition.new()
	spell.id = id
	spell.mana_cost = cost
	spell.cooldown_turns = cd
	spell.effect_type = eff
	spell.target_type = tgt
	spell.base_power = base_pwr
	spell.escalation_multiplier = mult
	spell.max_escalation_turns = 3
	return spell


func _assert_loc_key(key: String, context: String) -> void:
	if key == "":
		return
	var translated: String = tr(key)
	assert_ne(translated, key, "%s: ключ '%s' отсутствует в localization.csv" % [context, key])
	assert_ne(translated, "", "%s: ключ '%s' имеет пустой перевод" % [context, key])


func test_combat_keywords_demo() -> void:
	var config := BattleConfig.new()
	config.start_mana = 10
	var leech := _make_test_creature("test_leech", 3, 2, 5, "", ["lifesteal"])
	var loot := _make_test_creature("test_loot", 2, 2, 1, "", ["deathrattle_draw"])
	var extra_card := _make_test_creature("test_extra", 1, 1, 2, "")
	var shield_unit := _make_test_creature("test_shield", 3, 3, 2, "", ["divine_shield"])
	var taunt_unit := _make_test_creature("test_taunt", 2, 2, 4, "", ["taunt"])

	var state := BattleState.new()
	state.setup(config, [extra_card], [], 30)
	state.player_hp = 20

	var sys := ActionSystem.new(state)
	sys.start_turn(true)
	state.player_hand.clear()
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), leech, true))
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), loot, true))

	assert_true(sys.play_creature(true, 0, 0), "Существо с вампиризмом выходит на стол")
	assert_true(sys.play_creature(true, 0, 1), "Существо с предсмертным хрипом выходит на стол")

	sys.start_turn(false)
	state.enemy_hand.clear()
	state.enemy_hand.append(CardInstance.create_creature(state.allocate_id(), shield_unit, false))
	state.enemy_hand.append(CardInstance.create_creature(state.allocate_id(), taunt_unit, false))
	assert_true(sys.play_creature(false, 0, 0), "Существо со щитом выходит у врага")
	assert_true(sys.play_creature(false, 0, 1), "Существо с провокацией выходит у врага")

	sys.start_turn(true)
	assert_false(sys.attack(true, 0, 0), "Провокация не даёт бить цель без провокации")
	assert_false(sys.attack(true, 0, -1), "Провокация не даёт бить Босса")

	assert_true(sys.attack(true, 0, 1), "Атака по цели с провокацией")
	assert_eq(state.enemy_board[1].current_health, 2, "У цели с провокацией осталось 2 ХП")
	assert_eq(state.player_hp, 22, "Вытягивание жизни восстановило 2 ХП герою")

	var hand_before: int = state.player_hand.size()
	assert_true(sys.attack(true, 1, 1), "Размен с активацией предсмертного хрипа")
	assert_null(state.enemy_board[1], "Цель врага погибла")
	assert_null(state.player_board[1], "Атакующий погиб")
	assert_eq(state.player_hand.size(), hand_before + 1, "Предсмертный хрип добрал 1 карту")

	sys.start_turn(false)
	sys.start_turn(true)
	var hp_before_shield_hit: int = state.player_hp
	assert_true(sys.attack(true, 0, 0), "Удар в Божественный щит")
	assert_false(state.enemy_board[0].has_divine_shield, "Божественный щит сбит")
	assert_eq(state.enemy_board[0].current_health, 2, "Здоровье цели со щитом не уменьшилось")
	assert_eq(state.player_hp, hp_before_shield_hit, "Удар в Божественный щит нанёс 0 урона")


func test_environment_damage_condition_replace_and_3_turns() -> void:
	var config := BattleConfig.new()
	config.start_mana = 5
	var dummy := _make_test_creature("dummy", 1, 0, 20, "")
	var striker := _make_test_creature("striker", 1, 5, 20, "")
	var state := BattleState.new()
	state.setup(config, [striker, striker], [dummy, dummy], 30)

	var boss_env := ZoneEffect.new()
	boss_env.id = "test_boss_env"
	boss_env.owner_is_player = false
	boss_env.duration_turns = 3
	boss_env.remaining_turns = 3
	boss_env.power = 1
	state.player_half_env = boss_env.clone_runtime()
	state.enemy_half_env = boss_env.clone_runtime()

	var player_env := ZoneEffect.new()
	player_env.id = "test_player_env"
	player_env.condition_type = ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS
	player_env.target_count = 10
	player_env.duration_turns = 3
	player_env.power = 1
	state.player_prepared_env = player_env

	var sys := ActionSystem.new(state)
	sys.start_turn(true)
	sys.play_creature(true, 0, 0)
	sys.start_turn(false)
	sys.play_creature(false, 0, 0)

	sys.start_turn(true)
	sys.attack(true, 0, 0)
	assert_eq(state.player_prepared_env.current_progress, 0, "Условие не копится, пока обе половины заняты")

	sys.start_turn(false)
	sys.start_turn(true)
	sys.start_turn(false)
	assert_null(state.player_half_env, "Окружение босса исчезло")

	sys.start_turn(true)
	sys.attack(true, 0, 0)
	sys.start_turn(false)
	sys.start_turn(true)
	sys.attack(true, 0, 0)
	assert_true(state.player_prepared_env.is_ready_to_activate(), "После 10 урона окружение готово")
	assert_true(sys.activate_prepared_environment(true), "Активация окружения")
	assert_eq(state.enemy_half_env.remaining_turns, 3, "Длительность 3 хода")


func test_stun_persists_through_opponent_turn() -> void:
	var config := BattleConfig.new()
	config.start_mana = 10
	var charm := _make_test_spell("charm", 1, 2, 1, 1.0, SpellDefinition.EffectType.STUN_CONTROL, SpellDefinition.TargetType.ENEMY_UNIT)
	var caster_def := _make_test_creature("caster", 1, 1, 3, "charm")
	var brute_def := _make_test_creature("brute", 1, 4, 4, "")

	var state := BattleState.new()
	state.setup(config, [caster_def], [brute_def], 30)
	var sys := ActionSystem.new(state, {"charm": charm})

	sys.start_turn(true)
	sys.play_creature(true, 0, 0)
	sys.end_turn(true)

	sys.start_turn(false)
	sys.play_creature(false, 0, 0)
	sys.end_turn(false)

	sys.start_turn(true)
	var enemy_unit: CardInstance = state.enemy_board[0]
	assert_true(sys.cast_unit_spell(true, 0, enemy_unit.instance_id), "Оглушение успешно применено")
	assert_true(enemy_unit.is_stunned, "Враг оглушён")
	sys.end_turn(true)

	sys.start_turn(false)
	assert_true(enemy_unit.is_stunned, "Оглушение не сбросилось в начале хода врага")
	assert_eq(enemy_unit.actions_left, 0, "Оглушённый враг не получил очков атаки")
	assert_false(sys.attack(false, 0, -1), "Оглушённый враг не может атаковать")
	sys.end_turn(false)

	sys.start_turn(true)
	assert_false(enemy_unit.is_stunned, "Оглушение спало после пропуска хода врагом")


func test_target_type_buff_draw_reshuffle_and_boss_heal() -> void:
	var config := BattleConfig.new()
	config.start_mana = 10
	var bolt := _make_test_spell("bolt", 1, 2, 2, 1.0, SpellDefinition.EffectType.DAMAGE, SpellDefinition.TargetType.ENEMY_UNIT)
	var buff := _make_test_spell("rage", 1, 2, 2, 1.0, SpellDefinition.EffectType.BUFF_STATS, SpellDefinition.TargetType.ALLY_UNIT)
	var draw_sp := _make_test_spell("greed", 1, 2, 1, 1.0, SpellDefinition.EffectType.DRAW_CARDS, SpellDefinition.TargetType.NONE)
	var ls_sp := _make_test_spell("ls", 1, 2, 10, 1.0, SpellDefinition.EffectType.HEAL_LIFESTEAL, SpellDefinition.TargetType.ENEMY_UNIT)

	var u1 := _make_test_creature("u1", 1, 2, 3, "bolt")
	var u2 := _make_test_creature("u2", 1, 1, 4, "rage")
	var u3 := _make_test_creature("u3", 1, 1, 2, "greed", ["spell_rush"])
	var boss_u := _make_test_creature("boss_u", 1, 2, 10, "ls", ["spell_rush"])

	var state := BattleState.new()
	state.setup(config, [], [boss_u], 60)
	state.enemy_hp = 52
	var sys := ActionSystem.new(state, {"bolt": bolt, "rage": buff, "greed": draw_sp, "ls": ls_sp})

	sys.start_turn(true)
	state.player_hand.clear()
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), u1, true, bolt))
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), u2, true, buff))
	sys.play_creature(true, 0, 0)
	sys.play_creature(true, 0, 1)
	sys.end_turn(true)

	sys.start_turn(false)
	sys.play_creature(false, 0, 0)
	assert_true(sys.cast_unit_spell(false, 0, state.player_board[0].instance_id), "Босс применяет вампиризм")
	assert_eq(state.enemy_hp, 60, "ХП босса лечится до enemy_max_hp (60)")
	sys.end_turn(false)

	sys.start_turn(true)
	var ally_id: int = state.player_board[1].instance_id
	var enemy_id: int = state.enemy_board[0].instance_id
	assert_false(sys.cast_unit_spell(true, 0, ally_id), "Урон по врагу нельзя применить на союзника")
	assert_false(sys.cast_unit_spell(true, 1, enemy_id), "Бафф союзника нельзя применить на врага")
	assert_true(sys.cast_unit_spell(true, 1, ally_id), "Бафф успешно накладывается на союзника")
	assert_eq(state.player_board[1].current_attack, 3, "Атака союзника выросла на +2")
	assert_eq(state.player_board[1].current_health, 6, "Здоровье союзника выросло на +2")

	state.player_deck.clear()
	state.player_discard.append(u3)
	var hand_sz: int = state.player_hand.size()
	var spell_u := CardInstance.create_creature(state.allocate_id(), u3, true, draw_sp)
	state.player_board[2] = spell_u
	assert_true(sys.cast_unit_spell(true, 2, -1), "Заклинание добора срабатывает")
	assert_eq(state.player_hand.size(), hand_sz + 1, "Сброс замешался в колоду и карта добралась в руку")


func test_7_slots_and_hand_limit_burn() -> void:
	var config := BattleConfig.new()
	assert_eq(config.board_slots_per_side, 7, "Конфигурация рассчитана на 7 слотов")
	assert_eq(config.hand_limit, 8, "Лимит руки равен 8 картам")
	config.start_mana = 10

	var token := _make_test_creature("token", 1, 1, 1, "")
	var deck: Array[CardDefinition] = []
	for i in range(12):
		deck.append(token)

	var state := BattleState.new()
	state.setup(config, deck, [], 30)
	var sys := ActionSystem.new(state)
	sys.start_turn(true)

	while state.player_hand.size() < config.hand_limit:
		sys.draw_card(true)
	assert_eq(state.player_hand.size(), 8, "В руке ровно 8 карт")

	sys.draw_card(true)
	assert_eq(state.player_hand.size(), 8, "Размер руки остался 8")
	assert_eq(state.player_discard.size(), 1, "Сгоревшая карта попала в сброс")

	for slot in range(7):
		assert_true(sys.play_creature(true, 0, slot), "Призыв в слот %d из 7" % slot)
	assert_false(sys.play_creature(true, 0, 0), "Нельзя призвать в занятый слот")
	assert_false(sys.play_creature(true, 0, 7), "Слот с индексом 7 за пределами 7-слотового ряда")


func test_bound_spell_clone_isolation() -> void:
	GameData.ensure_loaded()
	assert_gt(GameData.creatures.size(), 0, "В data/creatures.json есть хотя бы одно существо")
	var prev_owned: Dictionary = SaveManager.owned_creatures.duplicate(true)

	var sample_id: String = str(GameData.creatures.keys()[0])
	var sample_def: CardDefinition = GameData.get_creature(sample_id)
	assert_not_null(sample_def, "Первое существо загружено из creatures.json")

	var spell_id: String = sample_def.default_spell_id
	if spell_id == "" and not GameData.spells.is_empty():
		spell_id = str(GameData.spells.keys()[0])
	var base_spell: SpellDefinition = GameData.get_spell(spell_id)
	assert_not_null(base_spell, "Заклинание существа загружено из spells.json")
	var base_power_orig: int = base_spell.base_power

	for cid in SaveManager.owned_creatures.keys():
		var entry: Dictionary = SaveManager.owned_creatures[cid]
		entry["deck_copies"] = 0

	var target_def := _make_test_creature("dummy_target", 1, 0, 20, "")
	SaveManager.owned_creatures[sample_id] = {
		"deck_copies": 1
	}

	var player_deck: Array[CardDefinition] = SaveManager.build_player_deck()
	var config := BattleConfig.new()
	config.start_mana = 10
	var state := BattleState.new()
	state.setup(config, player_deck, [target_def], 30)
	var sys := ActionSystem.new(state, GameData.spells)

	sys.start_turn(true)
	assert_true(sys.play_creature(true, 0, 0), "Актуальное существо выходит на стол")
	var unit: CardInstance = state.player_board[0]
	assert_not_null(unit.bound_spell, "У существа на столе есть привязанное заклинание")
	assert_eq(unit.bound_spell.id, spell_id, "Привязанное заклинание перенесено из default_spell_id")

	var unit_copy: CardInstance = unit.clone()
	unit_copy.bound_spell.base_power = base_power_orig + 99
	assert_eq(unit.bound_spell.base_power, base_power_orig, "Клонирование CardInstance изолирует bound_spell")
	assert_eq(base_spell.base_power, base_power_orig, "Базовый ресурс в GameData не мутировал")

	SaveManager.owned_creatures = prev_owned

func test_zone_effect_spells_cast_turns_passed_and_own_half_only() -> void:
	var config := BattleConfig.new()
	config.start_mana = 5
	var buff := _make_test_spell("rage", 1, 1, 2, 1.0, SpellDefinition.EffectType.BUFF_STATS, SpellDefinition.TargetType.ALLY_UNIT)
	var caster_def := _make_test_creature("caster", 1, 1, 4, "rage", ["spell_rush"])
	var state := BattleState.new()
	state.setup(config, [caster_def], [], 30)

	var own_zone := ZoneEffect.new()
	own_zone.id = "own_buff_zone"
	own_zone.condition_type = ZoneEffect.ConditionType.SPELLS_CAST
	own_zone.replace_mode = ZoneEffect.ReplaceMode.OWN_HALF_ONLY
	own_zone.target_count = 1
	own_zone.duration_turns = 2
	own_zone.effect_id = "ally_buff"
	own_zone.power = 2
	state.player_prepared_env = own_zone

	var sys := ActionSystem.new(state, {"rage": buff})
	sys.start_turn(true)
	sys.play_creature(true, 0, 0)
	var ally_id: int = state.player_board[0].instance_id
	assert_true(sys.cast_unit_spell(true, 0, ally_id), "Каст баффа на союзника")
	assert_true(state.player_prepared_env.is_ready_to_activate(), "Условие SPELLS_CAST зарядило окружение")
	assert_true(sys.activate_prepared_environment(true), "Активация OWN_HALF_ONLY окружения")
	assert_not_null(state.player_half_env, "Окружение заняло половину игрока")
	assert_null(state.enemy_half_env, "Половина противника осталась свободной")

	sys.end_turn(true)
	sys.start_turn(false)
	sys.end_turn(false)
	sys.start_turn(true)
	assert_eq(state.player_board[0].current_attack, 5, "Тик OWN_HALF_ONLY баффа увеличил атаку союзника до 5")
	assert_eq(state.player_board[0].current_health, 8, "Тик OWN_HALF_ONLY баффа увеличил здоровье союзника до 8")

	var turn_zone := ZoneEffect.new()
	turn_zone.id = "turn_counter_zone"
	turn_zone.condition_type = ZoneEffect.ConditionType.TURNS_PASSED
	turn_zone.target_count = 2
	state.player_prepared_env = turn_zone

	sys.end_turn(true)
	sys.start_turn(false)
	sys.end_turn(false)
	sys.start_turn(true)
	assert_eq(state.player_prepared_env.current_progress, 1, "TURNS_PASSED накопил 1 ход")
	sys.end_turn(true)
	sys.start_turn(false)
	sys.end_turn(false)
	sys.start_turn(true)
	assert_true(state.player_prepared_env.is_ready_to_activate(), "TURNS_PASSED зарядился за 2 хода")


func test_data_contracts_and_enemy_ai_turn() -> void:
	GameData.ensure_loaded()
	assert_gt(GameData.creatures.size(), 0, "База существ не пуста")
	for cid in GameData.creatures.keys():
		var cdef: CardDefinition = GameData.get_creature(str(cid))
		assert_not_null(cdef, "Существо %s валидно" % str(cid))
		if cdef.default_spell_id != "":
			assert_not_null(GameData.get_spell(cdef.default_spell_id), "У существа %s валидное заклинание %s" % [str(cid), cdef.default_spell_id])

	for bid in GameData.boss_order:
		var boss: BossDefinition = GameData.get_boss(bid)
		assert_not_null(boss, "Босс %s загружен" % bid)
		assert_not_null(GameData.get_environment(boss.start_env_id), "У босса %s валидный start_env_id" % bid)
		assert_not_null(GameData.get_environment(boss.prepared_env_id), "У босса %s валидный prepared_env_id" % bid)
		assert_not_null(GameData.get_environment(boss.reward_env_id), "У босса %s валидный reward_env_id" % bid)
		assert_gt(GameData.build_boss_deck(boss).size(), 0, "Колода босса %s не пуста" % bid)

	var first_id: String = str(GameData.creatures.keys()[0])
	var first_def: CardDefinition = GameData.get_creature(first_id)
	var config := BattleConfig.new()
	config.start_mana = 3
	var state := BattleState.new()
	state.setup(config, [first_def], [first_def, first_def], 30)
	var sys := ActionSystem.new(state, GameData.spells)

	sys.start_turn(false)
	var ai_logs: Array[String] = EnemyAI.execute_turn(sys)
	assert_gt(ai_logs.size(), 0, "EnemyAI выполнил действия на своём ходу")
	assert_not_null(state.enemy_board[0], "EnemyAI призвал существо на стол")
	var has_summon_code: bool = false
	for entry in ai_logs:
		if entry.begins_with("SUMMON:"):
			has_summon_code = true
			break
	assert_true(has_summon_code, "Лог EnemyAI содержит нейтральный код события SUMMON:")


func test_schema_and_asset_integrity() -> void:
	GameData.ensure_loaded()

	for cid in GameData.creatures.keys():
		var cdef: CardDefinition = GameData.get_creature(str(cid))
		assert_not_null(cdef, "creatures.json: существо %s загружено" % str(cid))
		_assert_loc_key(cdef.name_key, "creature %s name_key" % str(cid))
		_assert_loc_key(cdef.desc_key, "creature %s desc_key" % str(cid))
		for raw_tag in cdef.tags:
			assert_false(TraitRegistry.get_trait_info(raw_tag).is_empty(), "creatures.json: тег '%s' у %s зарегистрирован в TraitRegistry" % [raw_tag, str(cid)])

	for sid in GameData.spells.keys():
		var sp: SpellDefinition = GameData.get_spell(str(sid))
		assert_not_null(sp, "spells.json: заклинание %s загружено" % str(sid))
		_assert_loc_key(sp.name_key, "spell %s name_key" % str(sid))
		_assert_loc_key(sp.desc_key, "spell %s desc_key" % str(sid))

	for eid in GameData.environments.keys():
		var env_def: ZoneEffect = GameData.get_environment(str(eid))
		assert_not_null(env_def, "environments.json: окружение %s загружено" % str(eid))
		_assert_loc_key(env_def.name_key, "env %s name_key" % str(eid))
		_assert_loc_key(env_def.desc_key, "env %s desc_key" % str(eid))

	for trait_id in TraitRegistry.TRAITS.keys():
		var info: Dictionary = TraitRegistry.TRAITS[trait_id]
		for kfield in ["short_key", "card_key", "name_key", "desc_key"]:
			_assert_loc_key(str(info.get(kfield, "")), "TraitRegistry[%s].%s" % [str(trait_id), kfield])

	for token_key in ["CARD_ABYSSAL_CURSE", "CARD_ABYSSAL_CURSE_DESC", "CARD_SOUL_AGONY", "CARD_SOUL_AGONY_DESC"]:
		_assert_loc_key(token_key, "token key")

	for bid in GameData.boss_order:
		var boss: BossDefinition = GameData.get_boss(bid)
		assert_not_null(boss, "bosses.json: босс %s загружен" % bid)
		_assert_loc_key(boss.name_key, "boss %s name_key" % bid)
		_assert_loc_key(boss.desc_key, "boss %s desc_key" % bid)
		for ev_key in boss.events.keys():
			var ev_path: String = str(boss.events[ev_key])
			if ev_path != "":
				assert_true(ResourceLoader.exists(ev_path), "boss %s events.%s существует: %s" % [bid, str(ev_key), ev_path])
		if boss.post_victory_dtl != "":
			assert_true(ResourceLoader.exists(boss.post_victory_dtl), "boss %s post_victory_dtl существует: %s" % [bid, boss.post_victory_dtl])
		if boss.scene_config_path != "":
			assert_true(ResourceLoader.exists(boss.scene_config_path), "boss %s scene_config_path существует: %s" % [bid, boss.scene_config_path])

	var autoload_dir: DirAccess = DirAccess.open("res://autoload")
	assert_not_null(autoload_dir, "Папка res://autoload доступна")
	if autoload_dir != null:
		var extra_dirs: Array[String] = []
		autoload_dir.list_dir_begin()
		var entry_name: String = autoload_dir.get_next()
		while entry_name != "":
			if autoload_dir.current_is_dir() and not entry_name.begins_with("."):
				extra_dirs.append(entry_name)
			entry_name = autoload_dir.get_next()
		autoload_dir.list_dir_end()
		assert_eq(extra_dirs.size(), 0, "В res://autoload/ нет посторонних подпапок: %s" % str(extra_dirs))


func test_overheal_spell_lifesteal_and_future_mana() -> void:
	var config := BattleConfig.new()
	config.start_mana = 10
	var bolt := _make_test_spell("bolt", 1, 2, 2, 1.0, SpellDefinition.EffectType.DAMAGE, SpellDefinition.TargetType.ENEMY_UNIT)
	var oh_def := _make_test_creature("oh", 2, 2, 4, "", ["overheal"])
	var normal_ls_def := _make_test_creature("n_ls", 1, 2, 5, "bolt", ["lifesteal", "spell_rush"])
	var sp_ls_def := _make_test_creature("s_ls", 1, 2, 5, "bolt", ["spell_lifesteal", "spell_rush"])
	var dummy_def := _make_test_creature("dummy", 1, 0, 10, "")

	var state := BattleState.new()
	state.setup(config, [], [], 30)
	state.player_hp = 20
	var sys := ActionSystem.new(state, {"bolt": bolt})
	sys.start_turn(true)

	var oh_unit := CardInstance.create_creature(state.allocate_id(), oh_def, true, null)
	oh_unit.current_health = 3
	state.player_board[0] = oh_unit
	sys._heal_unit(oh_unit, 3, true)
	assert_eq(oh_unit.current_attack, 3, "overheal увеличил атаку на +1")
	assert_eq(oh_unit.max_health, 5, "overheal увеличил макс. ХП на +1")
	assert_eq(oh_unit.current_health, 5, "overheal долечил и добавил +1 ХП")

	var n_ls := CardInstance.create_creature(state.allocate_id(), normal_ls_def, true, bolt)
	var s_ls := CardInstance.create_creature(state.allocate_id(), sp_ls_def, true, bolt)
	var dummy := CardInstance.create_creature(state.allocate_id(), dummy_def, false, null)
	n_ls.current_health = 2
	s_ls.current_health = 2
	state.player_board[1] = n_ls
	state.player_board[2] = s_ls
	state.enemy_board[0] = dummy

	assert_false(n_ls.has_spell_lifesteal(), "Обычный lifesteal не приравнивается к spell_lifesteal")
	assert_true(s_ls.has_spell_lifesteal(), "Тег spell_lifesteal активен")

	assert_true(sys.cast_unit_spell(true, 1, dummy.instance_id), "Каст bolt существом с обычным lifesteal")
	assert_eq(n_ls.current_health, 2, "Обычный lifesteal не лечит кастера от заклинания")
	assert_eq(state.player_hp, 20, "Обычный lifesteal не лечит героя от заклинания")

	assert_true(sys.cast_unit_spell(true, 2, dummy.instance_id), "Каст bolt существом со spell_lifesteal")
	assert_eq(s_ls.current_health, 4, "spell_lifesteal лечит самого кастера на нанесённый урон")
	assert_eq(state.player_hp, 20, "spell_lifesteal не лечит героя")

	var fm_cfg := BattleConfig.new()
	fm_cfg.start_mana = 2
	var invest_def := _make_test_creature("inv", 2, 2, 3, "", ["future_mana"])
	var fm_state := BattleState.new()
	fm_state.setup(fm_cfg, [], [], 30)
	var fm_sys := ActionSystem.new(fm_state)

	fm_sys.start_turn(true)
	fm_state.player_hand.append(CardInstance.create_creature(fm_state.allocate_id(), invest_def, true, null))
	assert_true(fm_sys.play_creature(true, 0, 0), "Розыгрыш future_mana при нулевом остатке маны")
	assert_eq(fm_state.player_mana, 0, "Остаток маны равен 0")
	fm_sys.end_turn(true)
	fm_sys.start_turn(false)
	fm_sys.end_turn(false)
	fm_sys.start_turn(true)
	assert_eq(fm_state.player_mana, 3, "При нулевом остатке future_mana не даёт бонусной маны")

	fm_state.player_hand.append(CardInstance.create_creature(fm_state.allocate_id(), invest_def, true, null))
	assert_true(fm_sys.play_creature(true, 0, 1), "Розыгрыш future_mana с остатком 1 маны")
	assert_eq(fm_state.player_mana, 1, "Остаток маны равен 1")
	fm_sys.end_turn(true)
	fm_sys.start_turn(false)
	fm_sys.end_turn(false)
	fm_sys.start_turn(true)
	assert_eq(fm_state.player_mana, 5, "future_mana перенёс 1 остаточную ману на следующий ход (4 + 1)")


func test_overload_accumulation_and_reborn_cleanup() -> void:
	var config := BattleConfig.new()
	config.start_mana = 5
	var ov_def := _make_test_creature("ov", 1, 2, 2, "", ["overload_1"])
	var reb_def := _make_test_creature("reb", 2, 3, 2, "", ["reborn"])

	var state := BattleState.new()
	state.setup(config, [], [], 30)
	var sys := ActionSystem.new(state)
	sys.start_turn(true)

	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), ov_def, true, null))
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), ov_def, true, null))
	assert_true(sys.play_creature(true, 0, 0), "Первая карта с overload_1")
	assert_eq(state.player_locked_mana, 1, "После первой карты заблокирована 1 мана")
	assert_true(sys.play_creature(true, 0, 1), "Вторая карта с overload_1")
	assert_eq(state.player_locked_mana, 2, "После второй карты заблокированы 2 маны")

	sys.end_turn(true)
	sys.start_turn(false)
	sys.end_turn(false)
	sys.start_turn(true)
	assert_eq(state.player_mana, 4, "На следующем ходу мана снижена на сумму overload (6 - 2)")
	assert_eq(state.player_locked_mana, 0, "Блокировка маны сброшена в начале нового хода")

	var reb_unit := CardInstance.create_creature(state.allocate_id(), reb_def, true, null)
	reb_unit.current_attack = 6
	reb_unit.max_health = 5
	reb_unit.current_health = 5
	state.player_board[2] = reb_unit
	assert_true(TraitRegistry.collect_unit_tags(reb_unit).has("reborn"), "До срабатывания бейдж reborn виден")

	reb_unit.current_health = 0
	sys.run_death_reaper()
	assert_not_null(state.player_board[2], "Существо с reborn осталось на столе")
	assert_eq(reb_unit.current_attack, 3, "reborn сбросил атаку к базовой (3)")
	assert_eq(reb_unit.max_health, 2, "reborn сбросил макс. ХП к базовому (2)")
	assert_eq(reb_unit.current_health, 1, "reborn возродил с 1 ХП")
	assert_false(reb_unit.has_reborn, "Флаг has_reborn сброшен")
	assert_true(reb_unit.reborn_used, "Флаг reborn_used выставлен")
	assert_false(TraitRegistry.collect_unit_tags(reb_unit).has("reborn"), "Израсходованный reborn скрыт в TraitRegistry")

	reb_unit.current_health = 0
	sys.run_death_reaper()
	assert_null(state.player_board[2], "Повторная гибель окончательно убирает существо")


func test_magnetic_absorb_corrupt_infuse_and_dormant() -> void:
	var config := BattleConfig.new()
	config.start_mana = 10
	var base_def := _make_test_creature("base", 1, 2, 3, "")
	var mag_def := _make_test_creature("mag", 1, 2, 4, "", ["magnetic", "taunt"])
	var abs_def := _make_test_creature("abs", 1, 1, 1, "", ["absorb"])
	var cheap_def := _make_test_creature("cheap", 1, 1, 1, "")
	var pricey_def := _make_test_creature("pricey", 3, 2, 2, "")
	var corrupt_def := _make_test_creature("cor", 2, 2, 3, "", ["corrupt"])
	var infuse_def := _make_test_creature("inf", 3, 2, 3, "", ["infuse_2"])
	var dormant_def := _make_test_creature("dorm", 2, 2, 5, "", ["dormant_2", "stat_swap"])

	var state := BattleState.new()
	state.setup(config, [], [], 30)
	var sys := ActionSystem.new(state)
	sys.start_turn(true)

	state.player_board[0] = CardInstance.create_creature(state.allocate_id(), base_def, true, null)
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), mag_def, true, null))
	assert_true(sys.play_creature(true, 0, 0), "magnetic сливается с союзником в занятом слоте")
	assert_eq(state.player_board[0].current_attack, 4, "Атака после magnetic: 2 + 2")
	assert_eq(state.player_board[0].current_health, 7, "Здоровье после magnetic: 3 + 4")
	assert_true(state.player_board[0].has_taunt(), "Свойство taunt перенесено при magnetic")

	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), abs_def, true, null))
	assert_true(sys.play_creature(true, 0, 0), "Алиас absorb также сливается с союзником")
	assert_eq(state.player_board[0].current_attack, 5, "Атака после absorb: 4 + 1")

	var cor_card := CardInstance.create_creature(state.allocate_id(), corrupt_def, true, null)
	var inf_card := CardInstance.create_creature(state.allocate_id(), infuse_def, true, null)
	state.player_hand.append(cor_card)
	state.player_hand.append(inf_card)

	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), cheap_def, true, null))
	assert_true(sys.play_creature(true, 2, 1), "Розыгрыш дешёвой карты (цена 1)")
	assert_false(cor_card.is_corrupted, "corrupt не срабатывает от карты с ценой <= 2")

	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), pricey_def, true, null))
	assert_true(sys.play_creature(true, 2, 2), "Розыгрыш дорогой карты (цена 3)")
	assert_true(cor_card.is_corrupted, "corrupt активирован картой с ценой 3 > 2")
	assert_eq(cor_card.current_attack, 4, "corrupt дал +2 к атаке")
	assert_eq(cor_card.current_health, 5, "corrupt дал +2 к здоровью")

	state.player_board[1].current_health = 0
	sys.run_death_reaper()
	assert_eq(inf_card.infuse_progress, 1, "infuse_2 накопил прогресс 1/2")
	assert_false(inf_card.is_infused, "infuse_2 ещё не завершён")
	state.player_board[2].current_health = 0
	sys.run_death_reaper()
	assert_eq(inf_card.infuse_progress, 2, "infuse_2 накопил прогресс 2/2")
	assert_true(inf_card.is_infused, "infuse_2 активирован")
	assert_eq(inf_card.current_attack, 5, "infuse_2 дал +3 к атаке")
	assert_eq(inf_card.current_health, 6, "infuse_2 дал +3 к здоровью")

	state.player_mana = 10
	state.player_hand.clear()
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), dormant_def, true, null))
	assert_true(sys.play_creature(true, 0, 3), "Розыгрыш существа с dormant_2")
	var dorm_unit: CardInstance = state.player_board[3]
	assert_true(dorm_unit.is_dormant(), "Существо в спячке")
	assert_eq(dorm_unit.dormant_turns_left, 2, "Осталось 2 хода спячки")
	assert_eq(dorm_unit.take_damage(5), 0, "Спящее существо не получает урон")
	assert_eq(dorm_unit.current_attack, 2, "stat_swap не сработал до пробуждения")

	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), abs_def, true, null))
	assert_false(sys.play_creature(true, 0, 3), "Нельзя слить карту в спящего союзника")

	sys.end_turn(true)
	sys.start_turn(false)
	sys.end_turn(false)
	sys.start_turn(true)
	assert_true(dorm_unit.is_dormant(), "Через 1 ход спячка ещё активна")
	assert_eq(dorm_unit.dormant_turns_left, 1, "Остался 1 ход спячки")

	sys.end_turn(true)
	sys.start_turn(false)
	sys.end_turn(false)
	sys.start_turn(true)
	assert_false(dorm_unit.is_dormant(), "Через 2 хода существо проснулось")
	assert_eq(dorm_unit.current_attack, 5, "stat_swap сработал при пробуждении (атака = 5)")
	assert_eq(dorm_unit.current_health, 2, "stat_swap сработал при пробуждении (ХП = 2)")
	assert_eq(dorm_unit.actions_left, 1, "Пробудившееся существо получило очко атаки")


func test_cast_when_drawn_trap_and_stop_on_game_over() -> void:
	var config := BattleConfig.new()
	var safe_def := _make_test_creature("safe_card", 1, 1, 1, "")
	var trap_def := ActionSystem.create_soul_agony_trap_def(2)

	var state := BattleState.new()
	state.setup(config, [], [], 30)
	state.player_hp = 10
	state.player_deck = [safe_def, trap_def]
	var sys := ActionSystem.new(state)
	sys.start_turn(true)

	assert_eq(state.player_hp, 8, "Ловушка нанесла 2 урона герою")
	assert_eq(state.player_hand.size(), 1, "После ловушки автоматически добрана следующая карта")
	assert_eq(state.player_hand[0].get_definition_id(), "safe_card", "В руку пришла safe_card")

	var lethal_trap := ActionSystem.create_soul_agony_trap_def(5)
	state.player_hp = 3
	state.player_hand.clear()
	state.player_deck = [lethal_trap, lethal_trap, lethal_trap]
	sys.draw_card(true)

	assert_true(state.game_over, "Смертельная ловушка завершила бой")
	assert_false(state.player_won, "Игрок проиграл от ловушки")
	assert_eq(state.player_hp, -2, "Цикл добора остановился после первой летальной ловушки")
	assert_eq(state.player_deck.size(), 2, "Оставшиеся 2 ловушки не сработали после game_over")


func test_fire_mage_charge_cleave_frenzy_enrage() -> void:
	var config := BattleConfig.new()
	config.start_mana = 10
	var inferno := _make_test_spell("inferno", 2, 2, 4, 1.25, SpellDefinition.EffectType.DAMAGE, SpellDefinition.TargetType.ENEMY_UNIT)
	var bolt := _make_test_spell("bolt", 1, 2, 2, 1.5, SpellDefinition.EffectType.DAMAGE, SpellDefinition.TargetType.ENEMY_UNIT)

	var fm_def := _make_test_creature("fm", 4, 1, 3, "inferno", ["fire_mage_charge"])
	var cl_def := _make_test_creature("cl", 1, 3, 5, "", ["cleave", "charge"])
	var fr_def := _make_test_creature("fr", 1, 2, 6, "bolt", ["frenzy"])
	var en_def := _make_test_creature("en", 1, 2, 6, "", ["enrage"])
	var dummy_def := _make_test_creature("dummy", 1, 0, 6, "")

	var state := BattleState.new()
	state.setup(config, [], [], 30)
	var sys := ActionSystem.new(state, {"inferno": inferno, "bolt": bolt})
	sys.start_turn(true)

	state.enemy_board[0] = CardInstance.create_creature(state.allocate_id(), dummy_def, false, null)
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), fm_def, true, inferno))
	assert_true(sys.play_creature(true, 0, 0), "Огненная чародейка вышла на стол")
	var fm_unit: CardInstance = state.player_board[0]
	assert_true(fm_unit.fire_mage_charging, "Чародейка заряжается")

	sys.end_turn(true)
	sys.start_turn(false)
	sys.end_turn(false)
	sys.start_turn(true)
	assert_true(fm_unit.fire_mage_spent, "Взрыв fire_mage_charge сработал")
	assert_eq(fm_unit.current_attack, 0, "Атака чародейки обнулена после взрыва")
	assert_eq(fm_unit.actions_left, 0, "Чародейка не атакует после взрыва")
	assert_eq(state.enemy_board[0].current_health, 2, "Враг получил 4 урона от взрыва")
	assert_eq(state.enemy_hp, 26, "Вражеский герой получил 4 урона от взрыва")

	state.enemy_board[0] = CardInstance.create_creature(state.allocate_id(), dummy_def, false, null)
	state.enemy_board[1] = CardInstance.create_creature(state.allocate_id(), dummy_def, false, null)
	state.enemy_board[2] = CardInstance.create_creature(state.allocate_id(), dummy_def, false, null)
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), cl_def, true, null))
	assert_true(sys.play_creature(true, 0, 1), "Существо с cleave вышло на стол")
	assert_true(sys.attack(true, 1, 1), "Атака с cleave по среднему слоту")
	assert_eq(state.enemy_board[0].current_health, 3, "Левый сосед получил cleave-урон")
	assert_eq(state.enemy_board[1].current_health, 3, "Основная цель получила урон")
	assert_eq(state.enemy_board[2].current_health, 3, "Правый сосед получил cleave-урон")

	var fr_unit := CardInstance.create_creature(state.allocate_id(), fr_def, true, bolt)
	fr_unit.spell_cooldown_left = 2
	state.player_board[2] = fr_unit
	sys._deal_damage_to_unit(null, fr_unit, 1, false, true)
	assert_true(fr_unit.frenzy_triggered, "frenzy сработал при выживании после урона")
	assert_eq(fr_unit.current_attack, 4, "frenzy дал +2 к атаке")
	assert_eq(fr_unit.spell_cooldown_left, 0, "frenzy сбросил перезарядку заклинания")
	sys._deal_damage_to_unit(null, fr_unit, 1, false, true)
	assert_eq(fr_unit.current_attack, 4, "frenzy не срабатывает повторно")

	var en_unit := CardInstance.create_creature(state.allocate_id(), en_def, true, null)
	state.player_board[3] = en_unit
	sys._deal_damage_to_unit(null, en_unit, 1, false, true)
	assert_eq(en_unit.current_attack, 3, "enrage дал +1 к атаке после 1-го удара")
	sys._deal_damage_to_unit(null, en_unit, 1, false, true)
	assert_eq(en_unit.current_attack, 4, "enrage дал ещё +1 к атаке после 2-го удара")


func test_overkill_honorable_kill_combo_finale_manathirst_stat_swap() -> void:
	var config := BattleConfig.new()
	config.start_mana = 10
	var bolt := _make_test_spell("bolt", 1, 2, 2, 1.0, SpellDefinition.EffectType.DAMAGE, SpellDefinition.TargetType.ENEMY_UNIT)

	var ok_def := _make_test_creature("ok", 1, 5, 5, "", ["overkill", "charge"])
	var hk_def := _make_test_creature("hk", 1, 3, 5, "bolt", ["honorable_kill", "charge"])
	var filler_def := _make_test_creature("filler", 1, 1, 1, "")
	var combo_def := _make_test_creature("combo", 2, 2, 2, "", ["combo"])
	var swap_def := _make_test_creature("swap", 1, 1, 5, "", ["stat_swap"])
	var small_dummy := _make_test_creature("s_dummy", 1, 0, 2, "")
	var exact_dummy := _make_test_creature("e_dummy", 1, 0, 3, "")

	var state := BattleState.new()
	state.setup(config, [], [], 30)
	var sys := ActionSystem.new(state, {"bolt": bolt})
	sys.start_turn(true)

	state.enemy_board[0] = CardInstance.create_creature(state.allocate_id(), small_dummy, false, null)
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), ok_def, true, null))
	assert_true(sys.play_creature(true, 0, 0), "overkill выходит на стол")
	assert_true(sys.attack(true, 0, 0), "overkill атакует врага 0/2")
	assert_eq(state.enemy_hp, 27, "Избыточный урон 3 прошёл во вражеского героя")

	state.enemy_board[1] = CardInstance.create_creature(state.allocate_id(), exact_dummy, false, null)
	state.player_mana = 5
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), hk_def, true, bolt))
	assert_true(sys.play_creature(true, 0, 1), "honorable_kill выходит на стол")
	var hk_unit: CardInstance = state.player_board[1]
	hk_unit.spell_cooldown_left = 2
	assert_true(sys.attack(true, 1, 1), "honorable_kill наносит точный урон 3 по 0/3")
	assert_eq(hk_unit.spell_cooldown_left, 0, "honorable_kill сбросил перезарядку заклинания")
	assert_eq(state.player_mana, 5, "honorable_kill вернул 1 ману (5 - 1 + 1)")

	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), filler_def, true, null))
	assert_true(sys.play_creature(true, 0, 2), "Первая карта для запуска combo")
	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), combo_def, true, null))
	assert_true(sys.play_creature(true, 0, 3), "Карта с combo")
	assert_eq(state.player_board[3].current_attack, 3, "combo дал +1 к атаке")
	assert_eq(state.player_board[3].current_health, 3, "combo дал +1 к здоровью")

	state.player_hand.append(CardInstance.create_creature(state.allocate_id(), swap_def, true, null))
	assert_true(sys.play_creature(true, 0, 4), "Карта со stat_swap")
	assert_eq(state.player_board[4].current_attack, 5, "stat_swap перенёс ХП в атаку")
	assert_eq(state.player_board[4].current_health, 1, "stat_swap перенёс атаку в ХП")
	assert_eq(state.player_board[4].max_health, 5, "stat_swap сохранил max_health >= current_health")

	var fin_cfg := BattleConfig.new()
	fin_cfg.start_mana = 2
	var fin_def := _make_test_creature("fin", 2, 2, 2, "bolt", ["finale"])
	var mt_def := _make_test_creature("mt", 1, 1, 2, "", ["manathirst_4"])
	var tough_dummy := _make_test_creature("t_dummy", 1, 0, 6, "")
	var fin_state := BattleState.new()
	fin_state.setup(fin_cfg, [], [], 30)
	var fin_sys := ActionSystem.new(fin_state, {"bolt": bolt})

	fin_sys.start_turn(true)
	fin_state.player_hand.append(CardInstance.create_creature(fin_state.allocate_id(), fin_def, true, bolt))
	assert_true(fin_sys.play_creature(true, 0, 0), "finale при трате всей маны до 0")
	var fin_unit: CardInstance = fin_state.player_board[0]
	assert_eq(fin_unit.current_attack, 4, "finale на розыгрыше дал +2 к атаке")
	assert_eq(fin_unit.current_health, 4, "finale на розыгрыше дал +2 к здоровью")

	fin_sys.end_turn(true)
	fin_sys.start_turn(false)
	fin_sys.end_turn(false)
	fin_sys.start_turn(true)
	assert_eq(fin_state.player_max_mana, 3, "На 2-м ходу макс. мана равна 3")
	fin_state.player_hand.append(CardInstance.create_creature(fin_state.allocate_id(), mt_def, true, null))
	assert_true(fin_sys.play_creature(true, 0, 1), "manathirst_4 до достижения 4 маны")
	assert_eq(fin_state.player_board[1].current_attack, 1, "manathirst_4 не сработал при 3 мане")

	fin_state.enemy_board[0] = CardInstance.create_creature(fin_state.allocate_id(), tough_dummy, false, null)
	fin_state.player_mana = 1
	assert_true(fin_sys.cast_unit_spell(true, 0, fin_state.enemy_board[0].instance_id), "Каст bolt с finale при остатке 0 маны")
	assert_eq(fin_state.enemy_board[0].current_health, 3, "finale усилил заклинание на +1 (2 + 1 = 3 урона)")

	fin_sys.end_turn(true)
	fin_sys.start_turn(false)
	fin_sys.end_turn(false)
	fin_sys.start_turn(true)
	assert_eq(fin_state.player_max_mana, 4, "На 3-м ходу макс. мана равна 4")
	fin_state.player_hand.append(CardInstance.create_creature(fin_state.allocate_id(), mt_def, true, null))
	assert_true(fin_sys.play_creature(true, 0, 2), "manathirst_4 при достижении 4 маны")
	assert_eq(fin_state.player_board[2].current_attack, 3, "manathirst_4 дал +2 к атаке")
	assert_eq(fin_state.player_board[2].current_health, 4, "manathirst_4 дал +2 к здоровью")


func test_save_manager_legacy_migration_and_card_inspect_popup() -> void:
	GameData.ensure_loaded()
	var prev_snap: Dictionary = SaveManager.snapshot()
	var prev_locale: String = TranslationServer.get_locale()

	var starter_ids: Array[String] = SaveManager.get_starter_creature_ids()
	assert_eq(starter_ids.size(), SaveManager.STARTER_CREATURE_IDS.size(), "Количество стартовых существ совпадает со STARTER_CREATURE_IDS")
	for sid in SaveManager.STARTER_CREATURE_IDS:
		assert_true(starter_ids.has(sid), "Стартовое существо %s присутствует в SaveManager.get_starter_creature_ids()" % sid)

	var legacy_data: Dictionary = {
		"save_version": SaveManager.CURRENT_VERSION,
		"locale": "en",
		"equipped_env_id": "ENV_WINGS_HEAT",
		"unlocked_env_ids": ["Арена Гнева", "Жар Крылышек"],
		"defeated_bosses": ["BOSS_CHICKEN_LORD"],
		"story_flags": {"accepted_challenge": true},
		"owned_creatures": {
			"Бес": {
				"unlocked": true,
				"deck_copies": 2,
				"equipped_spell_id": "bolt",
				"unlocked_spells": ["bolt"],
				"spell_level": 4
			},
			"IMP": {
				"unlocked": true,
				"deck_copies": 1,
				"equipped_spell_id": "inferno",
				"unlocked_spells": ["inferno"],
				"spell_level": 1
			}
		}
	}
	assert_true(SaveManager.restore(legacy_data), "SaveManager.restore мигрирует старые ID")
	assert_eq(SaveManager.equipped_env_id, "ENV_WING_HEAT", "ENV_WINGS_HEAT мигрировал в ENV_WING_HEAT")
	assert_true(SaveManager.unlocked_env_ids.has("ENV_WRATH_ARENA"), "Арена Гнева мигрировала в ENV_WRATH_ARENA")
	assert_true(SaveManager.unlocked_env_ids.has("ENV_WING_HEAT"), "Жар Крылышек мигрировал в ENV_WING_HEAT")
	assert_true(SaveManager.defeated_bosses.has("BOSS_CHICKEN_LORD"), "defeated_bosses сохраняет побеждённых боссов")
	assert_true(bool(SaveManager.story_flags.get("accepted_challenge", false)), "story_flags сохраняет сюжетные флаги")
	assert_true(SaveManager.owned_creatures.has("CARD_01"), "Бес мигрировал в CARD_01")
	assert_eq(int(SaveManager.owned_creatures["CARD_01"]["deck_copies"]), 2, "Количество копий CARD_01 сохранено и не перезаписано дублем IMP")
	assert_false(SaveManager.owned_creatures["CARD_01"].has("spell_level"), "Удалённое поле spell_level не переносится в актуальное сохранение")
	assert_false(SaveManager.owned_creatures.has("Бес"), "Старый ключ Бес удалён")
	assert_false(SaveManager.owned_creatures.has("IMP"), "Старый ключ IMP удалён")

	SaveManager.restore(prev_snap)
	TranslationServer.set_locale(prev_locale)

	var bolt: SpellDefinition = GameData.get_spell("bolt")
	assert_not_null(bolt, "Заклинание bolt загружено для проверки CardInspectPopup")
	var delayed_def := _make_test_creature("delayed_inspect", 1, 1, 3, "bolt", [])
	var quick_def := _make_test_creature("quick_inspect", 1, 1, 3, "bolt", ["spell_rush"])

	var inst := CardInstance.create_creature(1, delayed_def, true, bolt)
	inst.turns_on_board = 0
	assert_false(inst.can_cast_bound_spell(10), "Без spell_rush каст в ход выхода запрещён")
	inst.turns_on_board = 1
	assert_eq(inst.get_bound_spell_power(), 2, "На 1-м рабочем ходу сила bolt равна p0 (2)")
	inst.turns_on_board = 2
	assert_eq(inst.get_bound_spell_power(), 3, "На 2-м рабочем ходу сила bolt равна p1 (3)")
	inst.turns_on_board = 3
	assert_eq(inst.get_bound_spell_power(), 4, "На 3-м рабочем ходу сила bolt равна p2 (4)")

	var popup := CardInspectPopup.new()
	add_child_autofree(popup)
	popup.show_creature(delayed_def, "bolt")
	assert_true(popup.details_label.text.contains("2 / 3 / 4"), "CardInspectPopup показывает p0/p1/p2 (2 / 3 / 4) для карты без spell_rush")
	assert_false(popup.details_label.text.contains("3 / 4 / 5"), "Сдвиг эскалации +1 ход устранён")

	popup.show_creature(quick_def, "bolt")
	assert_true(popup.details_label.text.contains("2"), "CardInspectPopup для spell_rush содержит p0 = 2")
	assert_true(popup.details_label.text.contains("5"), "CardInspectPopup для spell_rush содержит p3 = 5")

func _assert_visual_state_matches(v_state: BattleState, s_state: BattleState, ctx: String) -> void:
	assert_eq(v_state.turn_number, s_state.turn_number, "%s: turn_number" % ctx)
	assert_eq(v_state.player_turns_taken, s_state.player_turns_taken, "%s: player_turns_taken" % ctx)
	assert_eq(v_state.enemy_turns_taken, s_state.enemy_turns_taken, "%s: enemy_turns_taken" % ctx)
	assert_eq(v_state.is_player_turn, s_state.is_player_turn, "%s: is_player_turn" % ctx)
	assert_eq(v_state.game_over, s_state.game_over, "%s: game_over" % ctx)
	assert_eq(v_state.player_won, s_state.player_won, "%s: player_won" % ctx)

	assert_eq(v_state.player_hp, s_state.player_hp, "%s: player_hp" % ctx)
	assert_eq(v_state.player_max_hp, s_state.player_max_hp, "%s: player_max_hp" % ctx)
	assert_eq(v_state.player_armor, s_state.player_armor, "%s: player_armor" % ctx)
	assert_eq(v_state.enemy_hp, s_state.enemy_hp, "%s: enemy_hp" % ctx)
	assert_eq(v_state.enemy_max_hp, s_state.enemy_max_hp, "%s: enemy_max_hp" % ctx)
	assert_eq(v_state.enemy_armor, s_state.enemy_armor, "%s: enemy_armor" % ctx)

	assert_eq(v_state.player_mana, s_state.player_mana, "%s: player_mana" % ctx)
	assert_eq(v_state.player_max_mana, s_state.player_max_mana, "%s: player_max_mana" % ctx)
	assert_eq(v_state.player_locked_mana, s_state.player_locked_mana, "%s: player_locked_mana" % ctx)
	assert_eq(v_state.enemy_mana, s_state.enemy_mana, "%s: enemy_mana" % ctx)
	assert_eq(v_state.enemy_max_mana, s_state.enemy_max_mana, "%s: enemy_max_mana" % ctx)
	assert_eq(v_state.enemy_locked_mana, s_state.enemy_locked_mana, "%s: enemy_locked_mana" % ctx)

	assert_eq(v_state.cards_played_this_turn, s_state.cards_played_this_turn, "%s: cards_played_this_turn" % ctx)
	assert_eq(v_state.spells_cast_this_turn, s_state.spells_cast_this_turn, "%s: spells_cast_this_turn" % ctx)
	assert_eq(v_state.next_instance_id, s_state.next_instance_id, "%s: next_instance_id" % ctx)

	var pile_names: Array[String] = ["player_deck", "player_discard", "enemy_deck", "enemy_discard"]
	var v_piles: Array = [v_state.player_deck, v_state.player_discard, v_state.enemy_deck, v_state.enemy_discard]
	var s_piles: Array = [s_state.player_deck, s_state.player_discard, s_state.enemy_deck, s_state.enemy_discard]
	for p_idx in range(pile_names.size()):
		var v_ids: Array[String] = []
		var s_ids: Array[String] = []
		for def_v: CardDefinition in v_piles[p_idx]:
			v_ids.append(def_v.id if def_v != null else "")
		for def_s: CardDefinition in s_piles[p_idx]:
			s_ids.append(def_s.id if def_s != null else "")
		v_ids.sort()
		s_ids.sort()
		assert_eq(v_ids, s_ids, "%s: %s (multiset)" % [ctx, pile_names[p_idx]])

	var hand_names: Array[String] = ["player_hand", "enemy_hand"]
	var v_hands: Array = [v_state.player_hand, v_state.enemy_hand]
	var s_hands: Array = [s_state.player_hand, s_state.enemy_hand]
	for h_idx in range(hand_names.size()):
		var vh: Array[CardInstance] = v_hands[h_idx]
		var sh: Array[CardInstance] = s_hands[h_idx]
		assert_eq(vh.size(), sh.size(), "%s: %s size" % [ctx, hand_names[h_idx]])
		if vh.size() != sh.size():
			continue
		for i in range(sh.size()):
			var vc: CardInstance = vh[i]
			var sc: CardInstance = sh[i]
			assert_eq(vc != null, sc != null, "%s: %s[%d] nullness" % [ctx, hand_names[h_idx], i])
			if vc == null or sc == null:
				continue
			assert_eq(vc.instance_id, sc.instance_id, "%s: %s[%d].instance_id" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.get_definition_id(), sc.get_definition_id(), "%s: %s[%d].def_id" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.current_mana_cost, sc.current_mana_cost, "%s: %s[%d].mana" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.current_attack, sc.current_attack, "%s: %s[%d].atk" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.current_health, sc.current_health, "%s: %s[%d].hp" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.max_health, sc.max_health, "%s: %s[%d].max_hp" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.is_corrupted, sc.is_corrupted, "%s: %s[%d].is_corrupted" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.is_infused, sc.is_infused, "%s: %s[%d].is_infused" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.infuse_progress, sc.infuse_progress, "%s: %s[%d].infuse_progress" % [ctx, hand_names[h_idx], i])
			assert_eq(vc.is_curse, sc.is_curse, "%s: %s[%d].is_curse" % [ctx, hand_names[h_idx], i])
			var v_sp: String = vc.bound_spell.id if vc.bound_spell != null else ""
			var s_sp: String = sc.bound_spell.id if sc.bound_spell != null else ""
			assert_eq(v_sp, s_sp, "%s: %s[%d].bound_spell" % [ctx, hand_names[h_idx], i])

	var board_names: Array[String] = ["player_board", "enemy_board"]
	var v_boards: Array = [v_state.player_board, v_state.enemy_board]
	var s_boards: Array = [s_state.player_board, s_state.enemy_board]
	for b_idx in range(board_names.size()):
		var vb: Array[CardInstance] = v_boards[b_idx]
		var sb: Array[CardInstance] = s_boards[b_idx]
		assert_eq(vb.size(), sb.size(), "%s: %s size" % [ctx, board_names[b_idx]])
		if vb.size() != sb.size():
			continue
		for i in range(sb.size()):
			var vu: CardInstance = vb[i]
			var su: CardInstance = sb[i]
			assert_eq(vu != null, su != null, "%s: %s[%d] nullness" % [ctx, board_names[b_idx], i])
			if vu == null or su == null:
				continue
			assert_eq(vu.instance_id, su.instance_id, "%s: %s[%d].instance_id" % [ctx, board_names[b_idx], i])
			assert_eq(vu.get_definition_id(), su.get_definition_id(), "%s: %s[%d].def_id" % [ctx, board_names[b_idx], i])
			assert_eq(vu.current_attack, su.current_attack, "%s: %s[%d].atk" % [ctx, board_names[b_idx], i])
			assert_eq(vu.current_health, su.current_health, "%s: %s[%d].hp" % [ctx, board_names[b_idx], i])
			assert_eq(vu.max_health, su.max_health, "%s: %s[%d].max_hp" % [ctx, board_names[b_idx], i])
			assert_eq(vu.turns_on_board, su.turns_on_board, "%s: %s[%d].turns_on_board" % [ctx, board_names[b_idx], i])
			assert_eq(vu.actions_left, su.actions_left, "%s: %s[%d].actions_left" % [ctx, board_names[b_idx], i])
			assert_eq(vu.stun_turns_left, su.stun_turns_left, "%s: %s[%d].stun_turns_left" % [ctx, board_names[b_idx], i])
			assert_eq(vu.spell_cooldown_left, su.spell_cooldown_left, "%s: %s[%d].spell_cooldown_left" % [ctx, board_names[b_idx], i])
			assert_eq(vu.has_divine_shield, su.has_divine_shield, "%s: %s[%d].has_divine_shield" % [ctx, board_names[b_idx], i])
			assert_eq(vu.has_stealth, su.has_stealth, "%s: %s[%d].has_stealth" % [ctx, board_names[b_idx], i])
			assert_eq(vu.has_reborn, su.has_reborn, "%s: %s[%d].has_reborn" % [ctx, board_names[b_idx], i])
			assert_eq(vu.reborn_used, su.reborn_used, "%s: %s[%d].reborn_used" % [ctx, board_names[b_idx], i])
			assert_eq(vu.dormant_turns_left, su.dormant_turns_left, "%s: %s[%d].dormant_turns_left" % [ctx, board_names[b_idx], i])
			assert_eq(vu.frenzy_triggered, su.frenzy_triggered, "%s: %s[%d].frenzy_triggered" % [ctx, board_names[b_idx], i])
			assert_eq(vu.fire_mage_charging, su.fire_mage_charging, "%s: %s[%d].fire_mage_charging" % [ctx, board_names[b_idx], i])
			assert_eq(vu.fire_mage_spent, su.fire_mage_spent, "%s: %s[%d].fire_mage_spent" % [ctx, board_names[b_idx], i])
			var v_bsp: String = vu.bound_spell.id if vu.bound_spell != null else ""
			var s_bsp: String = su.bound_spell.id if su.bound_spell != null else ""
			assert_eq(v_bsp, s_bsp, "%s: %s[%d].bound_spell" % [ctx, board_names[b_idx], i])
			var v_tags: Array[String] = vu.active_tags.duplicate()
			var s_tags: Array[String] = su.active_tags.duplicate()
			v_tags.sort()
			s_tags.sort()
			assert_eq(v_tags, s_tags, "%s: %s[%d].active_tags" % [ctx, board_names[b_idx], i])

	var env_names: Array[String] = ["player_prepared_env", "enemy_prepared_env", "player_half_env", "enemy_half_env"]
	var v_envs: Array[ZoneEffect] = [v_state.player_prepared_env, v_state.enemy_prepared_env, v_state.player_half_env, v_state.enemy_half_env]
	var s_envs: Array[ZoneEffect] = [s_state.player_prepared_env, s_state.enemy_prepared_env, s_state.player_half_env, s_state.enemy_half_env]
	for e_idx in range(env_names.size()):
		var ve: ZoneEffect = v_envs[e_idx]
		var se: ZoneEffect = s_envs[e_idx]
		assert_eq(ve != null, se != null, "%s: %s nullness" % [ctx, env_names[e_idx]])
		if ve == null or se == null:
			continue
		assert_eq(ve.id, se.id, "%s: %s.id" % [ctx, env_names[e_idx]])
		assert_eq(ve.owner_is_player, se.owner_is_player, "%s: %s.owner_is_player" % [ctx, env_names[e_idx]])
		assert_eq(ve.remaining_turns, se.remaining_turns, "%s: %s.remaining_turns" % [ctx, env_names[e_idx]])
		assert_eq(ve.current_progress, se.current_progress, "%s: %s.current_progress" % [ctx, env_names[e_idx]])
		
func _run_scripted_player_turn(sys: ActionSystem) -> void:
	var st: BattleState = sys.state
	if st.game_over:
		return
	if st.player_prepared_env != null and st.player_prepared_env.is_ready_to_activate():
		sys.activate_prepared_environment(true)

	var safety_plays: int = 0
	while not st.game_over and safety_plays < 12:
		safety_plays += 1
		var played: bool = false
		for h_idx in range(st.player_hand.size()):
			var card: CardInstance = st.player_hand[h_idx]
			if card == null or card.current_mana_cost > st.player_mana:
				continue
			var chosen_slot: int = -1
			if card.has_magnetic():
				for s_idx in range(st.player_board.size()):
					if st.player_board[s_idx] != null and not st.player_board[s_idx].is_dormant():
						chosen_slot = s_idx
						break
			if chosen_slot == -1:
				for s_idx in range(st.player_board.size()):
					if st.player_board[s_idx] == null:
						chosen_slot = s_idx
						break
			if chosen_slot != -1 and sys.play_creature(true, h_idx, chosen_slot):
				played = true
				break
		if not played:
			break

	for s_idx in range(st.player_board.size()):
		if st.game_over:
			break
		var caster: CardInstance = st.player_board[s_idx]
		if caster == null or not sys.can_unit_cast_spell(caster, st.player_mana):
			continue
		var sp: SpellDefinition = caster.bound_spell
		var target_id: int = -999
		match sp.target_type:
			SpellDefinition.TargetType.NONE, SpellDefinition.TargetType.ALL_ENEMIES, SpellDefinition.TargetType.ENEMY_HERO:
				target_id = -1
			SpellDefinition.TargetType.ALLY_UNIT:
				for ally: CardInstance in st.player_board:
					if ally != null and not ally.is_dormant():
						target_id = ally.instance_id
						break
			SpellDefinition.TargetType.ENEMY_UNIT, SpellDefinition.TargetType.ANY_UNIT:
				for enemy: CardInstance in st.enemy_board:
					if enemy != null and not enemy.is_dormant() and not enemy.has_stealth and not enemy.has_elusive():
						target_id = enemy.instance_id
						break
				if target_id == -999 and sp.target_type == SpellDefinition.TargetType.ENEMY_UNIT and sp.effect_type != SpellDefinition.EffectType.STUN_CONTROL:
					target_id = -1
		if target_id != -999:
			sys.cast_unit_spell(true, s_idx, target_id)

	for s_idx in range(st.player_board.size()):
		if st.game_over:
			break
		var attacker: CardInstance = st.player_board[s_idx]
		if attacker == null or attacker.actions_left <= 0 or attacker.is_stunned or attacker.is_dormant() or attacker.current_attack <= 0:
			continue
		var taunt_slot: int = -1
		var first_valid_slot: int = -1
		for e_idx in range(st.enemy_board.size()):
			var defender: CardInstance = st.enemy_board[e_idx]
			if defender == null or defender.is_dormant() or defender.has_stealth:
				continue
			if first_valid_slot == -1:
				first_valid_slot = e_idx
			if defender.has_taunt() and taunt_slot == -1:
				taunt_slot = e_idx
		if taunt_slot != -1:
			sys.attack(true, s_idx, taunt_slot)
		elif first_valid_slot != -1:
			sys.attack(true, s_idx, first_valid_slot)
		elif not (attacker.turns_on_board == 0 and attacker.has_rush() and not attacker.has_charge()):
			sys.attack(true, s_idx, -1)
			
func test_visual_state_matches_battle_state_seeded() -> void:
	GameData.ensure_loaded()
	var pool: Array[CardDefinition] = []
	for idx in range(1, 36):
		var def: CardDefinition = GameData.get_creature("CARD_%02d" % idx)
		if def != null:
			pool.append(def)
	assert_true(pool.size() >= 12, "Загружен пул существ CARD_01..CARD_35 для проверки синхронности")

	var seeds: Array[int] = [101, 202, 303]
	var env_wrath: ZoneEffect = GameData.get_environment("ENV_WRATH_ARENA")
	var env_wing: ZoneEffect = GameData.get_environment("ENV_WING_HEAT")

	for seed_val: int in seeds:
		var cfg := BattleConfig.new()
		cfg.start_mana = 2
		cfg.player_start_hp = 30
		var p_deck: Array[CardDefinition] = []
		var e_deck: Array[CardDefinition] = []
		for i in range(12):
			p_deck.append(pool[(i * 3 + seed_val) % pool.size()])
			e_deck.append(pool[(i * 5 + seed_val + 1) % pool.size()])
		p_deck.append(ActionSystem.create_soul_agony_trap_def(1))
		e_deck.append(ActionSystem.create_soul_agony_trap_def(1))

		var st := BattleState.new()
		st.setup(cfg, p_deck, e_deck, 30, seed_val)
		if env_wrath != null:
			st.player_prepared_env = env_wrath.clone_runtime()
		if env_wing != null:
			st.enemy_prepared_env = env_wing.clone_runtime()

		var sys := ActionSystem.new(st)
		var v_state: BattleState = sys.state.clone()

		for _d in range(cfg.start_hand_size):
			sys.draw_card(true)
			sys.draw_card(false)
		var init_cmds: Array[VisualCommand] = sys.pop_commands()
		for cmd: VisualCommand in init_cmds:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
		_assert_visual_state_matches(v_state, sys.state, "seed=%d init" % seed_val)

		for turn_idx in range(1, 13):
			if sys.state.game_over:
				break

			sys.start_turn(true)
			var p_start_cmds: Array[VisualCommand] = sys.pop_commands()
			for cmd: VisualCommand in p_start_cmds:
				VisualStateApplier.apply_command_to_state(v_state, cmd)
			if sys.state.game_over:
				assert_eq(v_state.game_over, true, "seed=%d turn=%d p_start game_over" % [seed_val, turn_idx])
				assert_eq(v_state.player_won, sys.state.player_won, "seed=%d turn=%d p_start player_won" % [seed_val, turn_idx])
				assert_eq(v_state.player_hp, sys.state.player_hp, "seed=%d turn=%d p_start player_hp" % [seed_val, turn_idx])
				assert_eq(v_state.enemy_hp, sys.state.enemy_hp, "seed=%d turn=%d p_start enemy_hp" % [seed_val, turn_idx])
				break
			_assert_visual_state_matches(v_state, sys.state, "seed=%d turn=%d p_start" % [seed_val, turn_idx])

			_run_scripted_player_turn(sys)
			var p_play_cmds: Array[VisualCommand] = sys.pop_commands()
			for cmd: VisualCommand in p_play_cmds:
				VisualStateApplier.apply_command_to_state(v_state, cmd)
			_assert_visual_state_matches(v_state, sys.state, "seed=%d turn=%d p_play" % [seed_val, turn_idx])
			if sys.state.game_over:
				break

			sys.end_turn(true)
			var p_end_cmds: Array[VisualCommand] = sys.pop_commands()
			for cmd: VisualCommand in p_end_cmds:
				VisualStateApplier.apply_command_to_state(v_state, cmd)
			_assert_visual_state_matches(v_state, sys.state, "seed=%d turn=%d p_end" % [seed_val, turn_idx])

			sys.start_turn(false)
			var e_start_cmds: Array[VisualCommand] = sys.pop_commands()
			for cmd: VisualCommand in e_start_cmds:
				VisualStateApplier.apply_command_to_state(v_state, cmd)
			if sys.state.game_over:
				assert_eq(v_state.game_over, true, "seed=%d turn=%d e_start game_over" % [seed_val, turn_idx])
				assert_eq(v_state.player_won, sys.state.player_won, "seed=%d turn=%d e_start player_won" % [seed_val, turn_idx])
				assert_eq(v_state.player_hp, sys.state.player_hp, "seed=%d turn=%d e_start player_hp" % [seed_val, turn_idx])
				assert_eq(v_state.enemy_hp, sys.state.enemy_hp, "seed=%d turn=%d e_start enemy_hp" % [seed_val, turn_idx])
				break
			_assert_visual_state_matches(v_state, sys.state, "seed=%d turn=%d e_start" % [seed_val, turn_idx])

			EnemyAI.execute_turn(sys)
			var e_play_cmds: Array[VisualCommand] = sys.pop_commands()
			for cmd: VisualCommand in e_play_cmds:
				VisualStateApplier.apply_command_to_state(v_state, cmd)
			_assert_visual_state_matches(v_state, sys.state, "seed=%d turn=%d e_play" % [seed_val, turn_idx])
			if sys.state.game_over:
				break

			sys.end_turn(false)
			var e_end_cmds: Array[VisualCommand] = sys.pop_commands()
			for cmd: VisualCommand in e_end_cmds:
				VisualStateApplier.apply_command_to_state(v_state, cmd)
			_assert_visual_state_matches(v_state, sys.state, "seed=%d turn=%d e_end" % [seed_val, turn_idx])
