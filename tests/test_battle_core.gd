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


func test_bound_spell_level_and_clone_isolation() -> void:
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

	for cid in SaveManager.owned_creatures.keys():
		var entry: Dictionary = SaveManager.owned_creatures[cid]
		entry["deck_copies"] = 0

	var target_def := _make_test_creature("dummy_target", 1, 0, 20, "")
	SaveManager.owned_creatures[sample_id] = {
		"unlocked": true,
		"deck_copies": 1,
		"equipped_spell_id": spell_id,
		"unlocked_spells": [spell_id],
		"spell_level": 3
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
	assert_eq(unit.bound_spell.spell_level, 3, "Уровень заклинания перенесён из SaveManager")
	assert_eq(base_spell.spell_level, 1, "Базовый ресурс в GameData не мутировал")

	var unit_copy: CardInstance = unit.clone()
	unit_copy.bound_spell.spell_level = 5
	assert_eq(unit.bound_spell.spell_level, 3, "Клонирование CardInstance изолирует bound_spell")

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
