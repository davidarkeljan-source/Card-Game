class_name ActionSystem
extends RefCounted

const MAX_DEATH_REAPER_PASSES: int = 64

var state: BattleState
var spell_db: Dictionary = {}
var commands: Array[VisualCommand] = []

var _locked_mana: Dictionary = { true: 0, false: 0 }
var _next_turn_bonus_mana: Dictionary = { true: 0, false: 0 }
var _cards_played_this_turn: Dictionary = { true: 0, false: 0 }
var _friendly_deaths_total: Dictionary = { true: 0, false: 0 }


func _init(p_state: BattleState, p_spell_db: Dictionary = {}) -> void:
	state = p_state
	spell_db = p_spell_db
	if spell_db.is_empty():
		GameData.ensure_loaded()
		spell_db = GameData.spells


func pop_commands() -> Array[VisualCommand]:
	var out: Array[VisualCommand] = commands.duplicate()
	commands.clear()
	return out


## ============================================================================
## ЕДИНЫЙ ДОСТУП К СВОЙСТВАМ КАРТЫ НА ОСНОВЕ CardInstance И TraitRegistry
## ============================================================================

func _has_prop(unit: CardInstance, prop_name: String) -> bool:
	return unit != null and unit.has_tag(prop_name)


func _get_prop_value(unit: CardInstance, prop_name: String, default_val: int = 1) -> int:
	if unit == null:
		return 0
	return unit.get_tag_value(prop_name, default_val)


func _is_unit_dormant(unit: CardInstance) -> bool:
	return unit != null and unit.is_dormant()


func _is_unit_stealthed(unit: CardInstance) -> bool:
	return unit != null and unit.has_stealth


func _break_stealth(unit: CardInstance, for_player: bool) -> void:
	if unit != null and unit.has_stealth:
		unit.has_stealth = false
		commands.append(VisualCommand.make(VisualCommand.Type.STEALTH_BROKEN, for_player, unit.instance_id).mark_explicit())


func _build_bound_spell(def: CardDefinition) -> SpellDefinition:
	if def == null or def.default_spell_id == "":
		return null
	var base_sp: SpellDefinition = spell_db.get(def.default_spell_id, null)
	if base_sp == null:
		return null
	return base_sp.duplicate()


## ============================================================================
## ПРАВИЛА АКТИВАЦИИ И ЭСКАЛАЦИИ ЗАКЛИНАНИЙ
## ============================================================================

func can_unit_cast_spell(unit: CardInstance, available_mana: int) -> bool:
	if unit == null:
		return false
	return unit.can_cast_bound_spell(available_mana)


func get_effective_spell_power(unit: CardInstance) -> int:
	if unit == null:
		return 0
	return unit.get_bound_spell_power()


## ============================================================================
## НАЧАЛО И КОНЕЦ ХОДА (ДИСПЕТЧЕР)
## ============================================================================

func start_turn(for_player: bool) -> void:
	if state.game_over:
		return
	state.is_player_turn = for_player
	state.cards_played_this_turn = 0
	state.spells_cast_this_turn = 0
	_cards_played_this_turn[for_player] = 0

	var old_mana: int = state.player_mana if for_player else state.enemy_mana
	var old_max_mana: int = state.player_max_mana if for_player else state.enemy_max_mana
	var old_locked_mana: int = state.player_locked_mana if for_player else state.enemy_locked_mana

	var locked: int = int(_locked_mana.get(for_player, 0))
	var bonus_next: int = int(_next_turn_bonus_mana.get(for_player, 0))
	_locked_mana[for_player] = 0
	_next_turn_bonus_mana[for_player] = 0

	if for_player:
		state.player_turns_taken += 1
		state.turn_number = maxi(state.player_turns_taken, state.enemy_turns_taken)
		state.player_max_mana = mini(state.player_max_mana + 1, state.config.max_mana_cap) if state.player_turns_taken > 1 else state.config.start_mana
		state.player_mana = clampi(state.player_max_mana - locked + bonus_next, 0, state.config.max_mana_cap)
		state.player_locked_mana = 0
	else:
		state.enemy_turns_taken += 1
		state.turn_number = maxi(state.player_turns_taken, state.enemy_turns_taken)
		state.enemy_max_mana = mini(state.enemy_max_mana + 1, state.config.max_mana_cap) if state.enemy_turns_taken > 1 else state.config.start_mana
		state.enemy_mana = clampi(state.enemy_max_mana - locked + bonus_next, 0, state.config.max_mana_cap)
		state.enemy_locked_mana = 0

	var new_mana: int = state.player_mana if for_player else state.enemy_mana
	var new_max_mana: int = state.player_max_mana if for_player else state.enemy_max_mana
	commands.append(
		VisualCommand.make(VisualCommand.Type.TURN_STARTED, for_player, -1, -1, -1, state.turn_number)
			.with_mana_deltas(0, new_max_mana - old_max_mana, -old_locked_mana)
	)
	commands.append(
		VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, new_mana)
			.with_mana_deltas(new_mana - old_mana, 0, 0)
	)

	EnvironmentResolver.process_environment_turn(state, commands, for_player, Callable(self, "run_death_reaper"))
	if state.game_over:
		return

	_process_hand_curses_turn_start(for_player)
	if state.game_over:
		return

	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	for slot_idx in range(board.size()):
		var unit: CardInstance = board[slot_idx]
		if unit == null:
			continue
		unit.turns_on_board += 1

		## Обработка Спячки (Dormant)
		if unit.dormant_turns_left > 0:
			unit.dormant_turns_left -= 1
			if unit.dormant_turns_left == 0:
				_on_dormant_awaken(unit, for_player, slot_idx)
			else:
				unit.actions_left = 0
				continue

		## Обработка Огненной чародейки (подготовка фаербола на следующий ход)
		if unit.fire_mage_charging and not unit.fire_mage_spent:
			unit.fire_mage_charging = false
			unit.fire_mage_spent = true
			var old_atk: int = unit.current_attack
			unit.current_attack = 0
			_trigger_fire_mage_blast(unit, for_player, slot_idx, old_atk)
			if state.game_over:
				return

		if unit.fire_mage_spent:
			unit.actions_left = 0
		else:
			unit.actions_left = 0 if unit.is_stunned else unit.get_max_actions_per_turn()

		if unit.spell_cooldown_left > 0:
			unit.spell_cooldown_left -= 1

	draw_card(for_player)


func end_turn(for_player: bool) -> void:
	if state.game_over:
		return
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	for slot_idx in range(board.size()):
		var unit: CardInstance = board[slot_idx]
		if unit != null and unit.stun_turns_left > 0:
			unit.stun_turns_left -= 1
			commands.append(
				VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_idx, unit.stun_turns_left, "stun_tick")
					.with_status_overrides(-1, unit.stun_turns_left, -1)
			)


func _on_dormant_awaken(unit: CardInstance, for_player: bool, slot_idx: int) -> void:
	var awake_actions: int = 0 if (unit.is_stunned or unit.fire_mage_spent) else unit.get_max_actions_per_turn()
	commands.append(
		VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_idx, 0, "dormant")
			.with_status_overrides(-1, -1, awake_actions, 0)
	)
	AbilityResolver.trigger_on_play(state, commands, unit, for_player, slot_idx, false, _locked_mana, _next_turn_bonus_mana)


func _trigger_fire_mage_blast(unit: CardInstance, for_player: bool, slot_idx: int, old_atk: int = 0) -> void:
	var blast_dmg: int = maxi(3, get_effective_spell_power(unit))
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	commands.append(
		VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_idx, blast_dmg, "fire_mage_charge")
			.with_unit_deltas(-old_atk, 0, 0)
			.with_status_overrides(-1, -1, 0)
	)
	for enemy: CardInstance in opp_board:
		if enemy != null and enemy.current_health > 0 and not _is_unit_dormant(enemy):
			AbilityResolver.deal_damage_to_unit(state, commands, unit, enemy, blast_dmg, for_player, true)
	AbilityResolver.damage_hero(state, commands, not for_player, blast_dmg)
	run_death_reaper()


func _process_hand_curses_turn_start(for_player: bool) -> void:
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var total_curse_dmg: int = 0
	for card: CardInstance in hand:
		if card == null:
			continue
		if card.is_curse or _has_prop(card, "abyssal_curse"):
			var dmg: int = maxi(1, _get_prop_value(card, "abyssal_curse", 2))
			total_curse_dmg += dmg
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, card.instance_id, -1, -1, dmg, "abyssal_curse").mark_explicit())
	if total_curse_dmg > 0:
		AbilityResolver.damage_hero(state, commands, for_player, total_curse_dmg)
		run_death_reaper()


## ============================================================================
## ДОБОР КАРТ, ЛОВУШКИ ПРИ ВЗЯТИИ (CAST WHEN DRAWN) И ПРОКЛЯТИЯ
## ============================================================================

static func create_soul_agony_trap_def(dmg: int = 2) -> CardDefinition:
	var trap_def := CardDefinition.new()
	trap_def.id = "soul_agony"
	trap_def.name_key = "CARD_SOUL_AGONY"
	trap_def.desc_key = "CARD_SOUL_AGONY_DESC"
	trap_def.mana_cost = 0
	trap_def.attack = maxi(1, dmg)
	trap_def.health = 1
	trap_def.tags = ["cast_when_drawn_token"]
	return trap_def


func draw_card(for_player: bool) -> void:
	var deck: Array[CardDefinition] = state.player_deck if for_player else state.enemy_deck
	var discard: Array[CardDefinition] = state.player_discard if for_player else state.enemy_discard
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand

	while not state.game_over:
		if deck.is_empty():
			if discard.is_empty():
				return
			deck.append_array(discard)
			discard.clear()
			if state.rng == null:
				state.rng = RandomNumberGenerator.new()
				state.rng.randomize()
			for i in range(deck.size() - 1, 0, -1):
				var j: int = state.rng.randi_range(0, i)
				var tmp: CardDefinition = deck[i]
				deck[i] = deck[j]
				deck[j] = tmp
			commands.append(VisualCommand.make(VisualCommand.Type.DECK_RESHUFFLED, for_player).mark_explicit())

		var def: CardDefinition = deck.pop_back()
		if def == null:
			push_warning("ActionSystem.draw_card: обнаружена пустая запись (def == null) в колоде.")
			continue

		if def.has_tag("cast_when_drawn") or def.has_tag("cast_when_drawn_token"):
			_trigger_cast_when_drawn_trap(def, for_player)
			continue

		if hand.size() >= state.config.hand_limit:
			discard.append(def)
			commands.append(VisualCommand.make(VisualCommand.Type.CARD_BURNED, for_player, -1, -1, -1, 0, def.id).mark_explicit())
			return

		var spell: SpellDefinition = _build_bound_spell(def)
		var inst := CardInstance.create_creature(state.allocate_id(), def, for_player, spell)
		hand.append(inst)
		var draw_cmd := VisualCommand.make(VisualCommand.Type.CARD_DRAWN, for_player, inst.instance_id, -1, -1, 0, def.id)
		if spell != null:
			draw_cmd.with_spell_snapshot(spell.id)
		else:
			draw_cmd.mark_explicit()
		commands.append(draw_cmd)
		return


func _trigger_cast_when_drawn_trap(def: CardDefinition, for_player: bool) -> void:
	var dmg: int = maxi(1, def.attack)
	var trap_id: String = def.id if def.id != "" else "soul_agony"
	commands.append(VisualCommand.make(VisualCommand.Type.TRAP_TRIGGERED, for_player, -1, -1, -1, dmg, trap_id).mark_explicit())
	AbilityResolver.damage_hero(state, commands, for_player, dmg)
	run_death_reaper()


func _add_curse_to_hand(target_is_player: bool, dmg: int = 2) -> void:
	var hand: Array[CardInstance] = state.player_hand if target_is_player else state.enemy_hand
	if hand.size() >= state.config.hand_limit:
		return
	var safe_dmg: int = maxi(1, dmg)
	var curse_def := CardDefinition.new()
	curse_def.id = "abyssal_curse"
	curse_def.name_key = "CARD_ABYSSAL_CURSE"
	curse_def.desc_key = "CARD_ABYSSAL_CURSE_DESC"
	curse_def.mana_cost = 2
	curse_def.attack = 0
	curse_def.health = 1
	curse_def.tags = ["abyssal_curse_%d" % safe_dmg]
	var curse_inst := CardInstance.create_creature(state.allocate_id(), curse_def, target_is_player, null)
	curse_inst.is_curse = true
	hand.append(curse_inst)
	commands.append(VisualCommand.make(VisualCommand.Type.CURSE_ADDED, target_is_player, curse_inst.instance_id, -1, -1, safe_dmg, "abyssal_curse").mark_explicit())


## ============================================================================
## РОЗЫГРЫШ СУЩЕСТВА ИЗ РУКИ И СЛИЯНИЕ (MAGNETIC / ABSORB)
## ============================================================================

func play_creature(for_player: bool, hand_index: int, slot_index: int) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var mana: int = state.player_mana if for_player else state.enemy_mana
	if hand_index < 0 or hand_index >= hand.size():
		return false
	if slot_index < 0 or slot_index >= board.size():
		return false
	var card: CardInstance = hand[hand_index]
	if card == null or card.current_mana_cost > mana:
		return false

	var existing: CardInstance = board[slot_index]
	if existing != null:
		if not card.has_magnetic() or _is_unit_dormant(existing):
			return false
		return _merge_into_existing_unit(for_player, hand_index, slot_index, card, existing)

	var spent_mana: int = card.current_mana_cost
	if for_player:
		state.player_mana -= spent_mana
	else:
		state.enemy_mana -= spent_mana
	commands.append(
		VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana)
			.with_mana_deltas(-spent_mana, 0, 0)
	)

	hand.remove_at(hand_index)
	var was_combo: bool = int(_cards_played_this_turn.get(for_player, 0)) > 0
	_cards_played_this_turn[for_player] = int(_cards_played_this_turn.get(for_player, 0)) + 1
	state.cards_played_this_turn += 1

	card.turns_on_board = 0
	if card.bound_spell == null and card.creature_def != null and card.creature_def.default_spell_id != "":
		card.bound_spell = _build_bound_spell(card.creature_def)
	card.spell_cooldown_left = 0

	if card.is_dormant():
		card.actions_left = 0
	elif card.has_charge() or card.has_rush():
		card.actions_left = card.get_max_actions_per_turn()
	else:
		card.actions_left = 0

	board[slot_index] = card
	var def_id: String = card.creature_def.id if card.creature_def != null else ""
	var sum_cmd := VisualCommand.make(VisualCommand.Type.CREATURE_SUMMONED, for_player, card.instance_id, -1, slot_index, 0, def_id)
	sum_cmd.with_status_overrides(card.spell_cooldown_left, card.stun_turns_left, card.actions_left, card.dormant_turns_left)
	if card.bound_spell != null:
		sum_cmd.with_spell_snapshot(card.bound_spell.id)
	commands.append(sum_cmd)

	AbilityResolver.process_corrupt_in_hand(state, commands, for_player, spent_mana)
	if not card.is_dormant():
		AbilityResolver.trigger_on_play(state, commands, card, for_player, slot_idx_safe(slot_index, board.size()), was_combo, _locked_mana, _next_turn_bonus_mana)

	run_death_reaper()
	return true


func slot_idx_safe(slot_index: int, board_size: int) -> int:
	return clampi(slot_index, 0, maxi(0, board_size - 1))


func _merge_into_existing_unit(for_player: bool, hand_index: int, slot_index: int, card: CardInstance, target: CardInstance) -> bool:
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var spent_mana: int = card.current_mana_cost
	if for_player:
		state.player_mana -= spent_mana
	else:
		state.enemy_mana -= spent_mana
	commands.append(
		VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana)
			.with_mana_deltas(-spent_mana, 0, 0)
	)

	hand.remove_at(hand_index)
	_cards_played_this_turn[for_player] = int(_cards_played_this_turn.get(for_player, 0)) + 1
	state.cards_played_this_turn += 1

	var add_atk: int = maxi(0, card.current_attack)
	var add_hp: int = maxi(0, card.current_health)
	var add_max_hp: int = maxi(0, card.max_health)
	target.current_attack += add_atk
	target.current_health += add_hp
	target.max_health += add_max_hp
	target.merge_tags_from(card.active_tags)

	var trigger_tag: String = "absorb" if _has_prop(card, "absorb") else "magnetic"
	commands.append(
		VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, target.instance_id, card.instance_id, slot_index, add_atk, trigger_tag)
			.with_unit_deltas(add_atk, add_hp, add_max_hp)
	)
	AbilityResolver.process_corrupt_in_hand(state, commands, for_player, spent_mana)
	run_death_reaper()
	return true


## ============================================================================
## КАСТ ПРИВЯЗАННОГО ЗАКЛИНАНИЯ СО СТОЛА
## ============================================================================

func cast_unit_spell(for_player: bool, caster_slot: int, target_id: int = -1) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var mana: int = state.player_mana if for_player else state.enemy_mana
	if caster_slot < 0 or caster_slot >= board.size():
		return false
	var caster: CardInstance = board[caster_slot]
	if caster == null or not can_unit_cast_spell(caster, mana):
		return false

	var sp: SpellDefinition = caster.bound_spell
	if not _is_valid_spell_target(for_player, sp, target_id):
		return false

	var power: int = get_effective_spell_power(caster)
	if for_player:
		state.player_mana -= sp.mana_cost
	else:
		state.enemy_mana -= sp.mana_cost
	state.spells_cast_this_turn += 1

	var rem_mana: int = state.player_mana if for_player else state.enemy_mana
	if rem_mana == 0 and _has_prop(caster, "finale"):
		power += maxi(1, _get_prop_value(caster, "finale", 1))

	_break_stealth(caster, for_player)
	caster.spell_cooldown_left = maxi(1, sp.cooldown_turns)
	var spell_cmd := VisualCommand.make(VisualCommand.Type.SPELL_CAST, for_player, caster.instance_id, target_id, caster_slot, power, sp.id)
	spell_cmd.with_status_overrides(caster.spell_cooldown_left)
	commands.append(spell_cmd)
	commands.append(
		VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, rem_mana)
			.with_mana_deltas(-sp.mana_cost, 0, 0)
	)

	_resolve_unit_spell(for_player, caster, sp, target_id, power, spell_cmd)
	EnvironmentResolver.advance_progress(state, commands, for_player, ZoneEffect.ConditionType.SPELLS_CAST, 1)
	run_death_reaper()
	return true


func _resolve_unit_spell(for_player: bool, caster: CardInstance, sp: SpellDefinition, target_id: int, power: int, spell_cmd: VisualCommand = null) -> void:
	var effective_power: int = maxi(0, power)
	match sp.effect_type:
		SpellDefinition.EffectType.DAMAGE:
			if sp.target_type == SpellDefinition.TargetType.ALL_ENEMIES:
				var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
				var total_dealt: int = 0
				for enemy: CardInstance in opp_board:
					if enemy != null and enemy.current_health > 0 and not _is_unit_dormant(enemy):
						total_dealt += _apply_spell_damage_to_unit(for_player, caster, enemy, effective_power)
				total_dealt += AbilityResolver.damage_hero(state, commands, not for_player, effective_power)
				if total_dealt > 0 and caster.has_spell_lifesteal():
					AbilityResolver.heal_unit(commands, caster, total_dealt, for_player)
			else:
				var dealt: int = _apply_spell_damage_to_target(for_player, caster, target_id, effective_power)
				if dealt > 0 and caster.has_spell_lifesteal():
					AbilityResolver.heal_unit(commands, caster, dealt, for_player)
		SpellDefinition.EffectType.HEAL_LIFESTEAL:
			var dealt_ls: int = _apply_spell_damage_to_target(for_player, caster, target_id, effective_power)
			if dealt_ls > 0:
				AbilityResolver.heal_hero(state, commands, for_player, dealt_ls)
		SpellDefinition.EffectType.DRAW_CARDS:
			for _i in range(maxi(1, effective_power)):
				draw_card(for_player)
		SpellDefinition.EffectType.STUN_CONTROL:
			var unit: CardInstance = state.find_unit_by_id(target_id)
			if unit != null and not _is_unit_dormant(unit):
				unit.stun_turns_left = maxi(unit.stun_turns_left, 1)
				unit.actions_left = 0
				if spell_cmd != null:
					spell_cmd.with_status_overrides(caster.spell_cooldown_left, unit.stun_turns_left, 0)
		SpellDefinition.EffectType.BUFF_STATS:
			var ally: CardInstance = state.find_unit_by_id(target_id)
			if ally != null and not _is_unit_dormant(ally):
				AbilityResolver.add_stats(ally, effective_power, effective_power)
				if spell_cmd != null:
					spell_cmd.with_unit_deltas(effective_power, effective_power, effective_power)


func _apply_spell_damage_to_target(for_player: bool, caster: CardInstance, target_id: int, amount: int) -> int:
	if target_id < 0:
		return AbilityResolver.damage_hero(state, commands, not for_player, amount)
	var unit: CardInstance = state.find_unit_by_id(target_id)
	if unit == null or _is_unit_dormant(unit):
		return 0
	return _apply_spell_damage_to_unit(for_player, caster, unit, amount)


func _apply_spell_damage_to_unit(for_player: bool, caster: CardInstance, unit: CardInstance, amount: int) -> int:
	var target_is_player_unit: bool = state.player_board.has(unit)
	var pre_hp: int = unit.current_health
	var actual: int = AbilityResolver.deal_damage_to_unit(state, commands, caster, unit, amount, for_player, true)
	if actual > 0:
		if caster != null and caster.has_spell_poisonous() and unit.current_health > 0:
			var poison_dmg: int = unit.current_health
			unit.current_health = 0
			commands.append(
				VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, for_player, caster.instance_id, unit.instance_id, -1, poison_dmg, "spell_poisonous")
					.with_unit_deltas(0, -poison_dmg, 0)
			)
		if target_is_player_unit != for_player:
			EnvironmentResolver.on_damage_to_enemy_units(state, commands, for_player, actual)
		AbilityResolver.check_kill_triggers_from_damage(state, commands, caster, unit, pre_hp, actual, for_player)
	return actual


## ============================================================================
## АТАКА СУЩЕСТВАМИ
## ============================================================================

func attack(for_player: bool, attacker_slot: int, target_slot: int) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var my_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	if attacker_slot < 0 or attacker_slot >= my_board.size():
		return false
	var attacker: CardInstance = my_board[attacker_slot]
	if attacker == null or attacker.current_health <= 0 or attacker.actions_left <= 0 or attacker.is_stunned or _is_unit_dormant(attacker) or attacker.current_attack <= 0:
		return false

	## Rush (Натиск): в ход выхода нельзя бить вражеского героя
	if target_slot < 0 and attacker.turns_on_board == 0 and attacker.has_rush() and not attacker.has_charge():
		return false

	var has_taunt: bool = false
	for u: CardInstance in opp_board:
		if u != null and u.has_taunt():
			has_taunt = true
			break

	if target_slot < 0:
		if has_taunt:
			return false
		_break_stealth(attacker, for_player)
		attacker.actions_left -= 1
		var hero_dmg: int = attacker.current_attack
		commands.append(
			VisualCommand.make(VisualCommand.Type.ATTACK_EXECUTED, for_player, attacker.instance_id, -1, -1, hero_dmg)
				.with_status_overrides(-1, -1, attacker.actions_left)
		)
		var actual_hero_dmg: int = AbilityResolver.damage_hero(state, commands, not for_player, hero_dmg)
		if attacker.has_lifesteal() and actual_hero_dmg > 0:
			AbilityResolver.heal_hero(state, commands, for_player, actual_hero_dmg)
		run_death_reaper()
		return true

	if target_slot >= opp_board.size() or opp_board[target_slot] == null:
		return false
	var defender: CardInstance = opp_board[target_slot]
	if _is_unit_dormant(defender) or _is_unit_stealthed(defender):
		return false
	if has_taunt and not defender.has_taunt():
		return false

	_break_stealth(attacker, for_player)
	attacker.actions_left -= 1
	var dmg_to_defender: int = attacker.current_attack
	var dmg_to_attacker: int = 0 if _is_unit_dormant(defender) else defender.current_attack
	commands.append(
		VisualCommand.make(VisualCommand.Type.ATTACK_EXECUTED, for_player, attacker.instance_id, defender.instance_id, target_slot, dmg_to_defender)
			.with_status_overrides(-1, -1, attacker.actions_left)
	)

	var def_pre_hp: int = defender.current_health
	var actual_to_def: int = AbilityResolver.deal_damage_to_unit(state, commands, attacker, defender, dmg_to_defender, for_player, true)
	if actual_to_def > 0:
		EnvironmentResolver.on_damage_to_enemy_units(state, commands, for_player, actual_to_def)
		if attacker.has_lifesteal():
			AbilityResolver.heal_hero(state, commands, for_player, actual_to_def)
		if attacker.has_poisonous() and defender.current_health > 0:
			var poison_dmg: int = defender.current_health
			defender.current_health = 0
			commands.append(
				VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, for_player, attacker.instance_id, defender.instance_id, target_slot, poison_dmg, "poisonous")
					.with_unit_deltas(0, -poison_dmg, 0)
			)
		AbilityResolver.check_kill_triggers_from_damage(state, commands, attacker, defender, def_pre_hp, actual_to_def, for_player)

	## Cleave (Рассечение — урон соседним врагам)
	if attacker.has_cleave():
		var offsets: Array[int] = [-1, 1]
		for offset: int in offsets:
			var adj_slot: int = target_slot + offset
			if adj_slot >= 0 and adj_slot < opp_board.size():
				var cleave_target: CardInstance = opp_board[adj_slot]
				if cleave_target != null and cleave_target.current_health > 0 and not _is_unit_dormant(cleave_target):
					var cl_pre_hp: int = cleave_target.current_health
					var cl_actual: int = AbilityResolver.deal_damage_to_unit(state, commands, attacker, cleave_target, dmg_to_defender, for_player, true)
					if cl_actual > 0:
						EnvironmentResolver.on_damage_to_enemy_units(state, commands, for_player, cl_actual)
						if attacker.has_poisonous() and cleave_target.current_health > 0:
							var cl_poison_dmg: int = cleave_target.current_health
							cleave_target.current_health = 0
							commands.append(
								VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, for_player, attacker.instance_id, cleave_target.instance_id, adj_slot, cl_poison_dmg, "poisonous")
									.with_unit_deltas(0, -cl_poison_dmg, 0)
							)
						AbilityResolver.check_kill_triggers_from_damage(state, commands, attacker, cleave_target, cl_pre_hp, cl_actual, for_player)

	## Ответный удар защитника
	if dmg_to_attacker > 0:
		var atk_pre_hp: int = attacker.current_health
		var actual_to_atk: int = AbilityResolver.deal_damage_to_unit(state, commands, defender, attacker, dmg_to_attacker, not for_player, true)
		if actual_to_atk > 0:
			EnvironmentResolver.on_damage_to_enemy_units(state, commands, not for_player, actual_to_atk)
			if defender.has_lifesteal():
				AbilityResolver.heal_hero(state, commands, not for_player, actual_to_atk)
			if defender.has_poisonous() and attacker.current_health > 0:
				var ret_poison_dmg: int = attacker.current_health
				attacker.current_health = 0
				commands.append(
					VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, not for_player, defender.instance_id, attacker.instance_id, attacker_slot, ret_poison_dmg, "poisonous")
						.with_unit_deltas(0, -ret_poison_dmg, 0)
				)
			AbilityResolver.check_kill_triggers_from_damage(state, commands, defender, attacker, atk_pre_hp, actual_to_atk, not for_player)

	run_death_reaper()
	return true


## ============================================================================
## ФАСАДЫ ДЛЯ СОВМЕСТИМОСТИ (ОКРУЖЕНИЕ, УРОН/ЛЕЧЕНИЕ И ТЕСТЫ)
## ============================================================================

func activate_prepared_environment(for_player: bool) -> bool:
	return EnvironmentResolver.activate_prepared_environment(state, commands, for_player)


func _deal_damage_to_unit(source: CardInstance, target: CardInstance, amount: int, attacker_is_player: bool, emit_damage_cmd: bool) -> int:
	return AbilityResolver.deal_damage_to_unit(state, commands, source, target, amount, attacker_is_player, emit_damage_cmd)


func _heal_unit(unit: CardInstance, amount: int, owner_is_player: bool) -> void:
	AbilityResolver.heal_unit(commands, unit, amount, owner_is_player)


func _damage_hero(target_is_player: bool, amount: int) -> int:
	return AbilityResolver.damage_hero(state, commands, target_is_player, amount)


func _heal_hero(for_player: bool, amount: int) -> void:
	AbilityResolver.heal_hero(state, commands, for_player, amount)


## ============================================================================
## ЖНЕЦ СМЕРТИ И ПЕРЕРОЖДЕНИЕ (REBORN)
## ============================================================================

func run_death_reaper() -> void:
	var any_died: bool = true
	var passes: int = 0
	var sides: Array[bool] = [true, false]
	while any_died and not state.game_over:
		if passes >= MAX_DEATH_REAPER_PASSES:
			push_warning("ActionSystem.run_death_reaper: достигнут лимит проходов (%d), цикл остановлен." % MAX_DEATH_REAPER_PASSES)
			break
		passes += 1
		any_died = false
		for side: bool in sides:
			if state.game_over:
				break
			var board: Array[CardInstance] = state.player_board if side else state.enemy_board
			var discard: Array[CardDefinition] = state.player_discard if side else state.enemy_discard
			for i in range(board.size()):
				if state.game_over:
					break
				var u: CardInstance = board[i]
				if u != null and u.current_health <= 0:
					any_died = true
					## Засчитываем и первую смерть (до reborn), и окончательную гибель существа.
					EnvironmentResolver.on_unit_killed(state, commands, not side)
					AbilityResolver.on_friendly_unit_died(state, commands, u, side, _friendly_deaths_total)

					## Перерождение (Reborn): скрывает иконку reborn и сбрасывает атаку до базовой
					if (u.has_reborn or u.has_tag("reborn") or u.has_tag("phoenix_rebirth")) and not u.reborn_used:
						u.reset_for_rebirth()
						commands.append(
							VisualCommand.make(VisualCommand.Type.UNIT_REBORN, side, u.instance_id, -1, i, 1, "reborn")
								.with_status_overrides(u.spell_cooldown_left, u.stun_turns_left, u.actions_left, u.dormant_turns_left)
						)
						continue

					if u.creature_def != null:
						discard.append(u.creature_def)
					board[i] = null
					commands.append(VisualCommand.make(VisualCommand.Type.UNIT_DIED, side, u.instance_id, -1, i).mark_explicit())
					AbilityResolver.trigger_deathrattle(state, commands, u, side, Callable(self, "draw_card"))

	if not state.game_over and (state.player_hp <= 0 or state.enemy_hp <= 0):
		state.game_over = true
		state.player_won = state.enemy_hp <= 0 and state.player_hp > 0
		commands.append(VisualCommand.make(VisualCommand.Type.GAME_OVER, state.player_won).mark_explicit())


## ============================================================================
## ПРОВЕРКА ЦЕЛЕЙ ЗАКЛИНАНИЙ
## ============================================================================

func _is_valid_spell_target(for_player: bool, sp: SpellDefinition, target_id: int) -> bool:
	if sp == null:
		return false
	match sp.target_type:
		SpellDefinition.TargetType.NONE, SpellDefinition.TargetType.ALL_ENEMIES:
			return true
		SpellDefinition.TargetType.ENEMY_HERO:
			return target_id < 0
		SpellDefinition.TargetType.ENEMY_UNIT:
			if target_id < 0:
				return sp.effect_type != SpellDefinition.EffectType.STUN_CONTROL
			var enemy_unit: CardInstance = state.find_unit_by_id(target_id)
			if enemy_unit == null or enemy_unit.owner_is_player == for_player:
				return false
			if _is_unit_dormant(enemy_unit) or _is_unit_stealthed(enemy_unit) or enemy_unit.has_elusive():
				return false
			return true
		SpellDefinition.TargetType.ALLY_UNIT:
			if target_id < 0:
				return false
			var ally_unit: CardInstance = state.find_unit_by_id(target_id)
			return ally_unit != null and ally_unit.owner_is_player == for_player and not _is_unit_dormant(ally_unit)
		SpellDefinition.TargetType.ANY_UNIT:
			if target_id < 0:
				return false
			var any_unit: CardInstance = state.find_unit_by_id(target_id)
			if any_unit == null or _is_unit_dormant(any_unit):
				return false
			if any_unit.owner_is_player != for_player and (_is_unit_stealthed(any_unit) or any_unit.has_elusive()):
				return false
			return true
	return false
