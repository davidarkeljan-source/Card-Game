class_name ActionSystem
extends RefCounted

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
		commands.append(VisualCommand.make(VisualCommand.Type.STEALTH_BROKEN, for_player, unit.instance_id))


func _build_bound_spell(def: CardDefinition) -> SpellDefinition:
	if def == null or def.default_spell_id == "":
		return null
	var base_sp: SpellDefinition = spell_db.get(def.default_spell_id, null)
	if base_sp == null:
		return null
	var sp_copy: SpellDefinition = base_sp.duplicate()
	sp_copy.spell_level = maxi(1, def.bound_spell_level)
	return sp_copy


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
## НАЧАЛО И КОНЕЦ ХОДА
## ============================================================================

func start_turn(for_player: bool) -> void:
	if state.game_over:
		return
	state.is_player_turn = for_player
	state.cards_played_this_turn = 0
	state.spells_cast_this_turn = 0
	_cards_played_this_turn[for_player] = 0

	var locked: int = int(_locked_mana.get(for_player, 0))
	var bonus_next: int = int(_next_turn_bonus_mana.get(for_player, 0))
	_locked_mana[for_player] = 0
	_next_turn_bonus_mana[for_player] = 0

	if for_player:
		state.turn_number += 1
		state.player_max_mana = mini(state.player_max_mana + 1, state.config.max_mana_cap) if state.turn_number > 1 else state.config.start_mana
		state.player_mana = clampi(state.player_max_mana - locked + bonus_next, 0, state.config.max_mana_cap)
		state.player_locked_mana = 0
	else:
		state.enemy_max_mana = mini(state.enemy_max_mana + 1, state.config.max_mana_cap) if state.turn_number > 1 else state.config.start_mana
		state.enemy_mana = clampi(state.enemy_max_mana - locked + bonus_next, 0, state.config.max_mana_cap)
		state.enemy_locked_mana = 0

	commands.append(VisualCommand.make(VisualCommand.Type.TURN_STARTED, for_player, -1, -1, -1, state.turn_number))
	commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana))

	_process_environment_turn(for_player)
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
			unit.current_attack = 0
			_trigger_fire_mage_blast(unit, for_player, slot_idx)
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
	for unit in board:
		if unit != null and unit.stun_turns_left > 0:
			unit.stun_turns_left -= 1


func _on_dormant_awaken(unit: CardInstance, for_player: bool, slot_idx: int) -> void:
	commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_idx, 0, "dormant"))
	_trigger_on_play(unit, for_player, slot_idx, false)


func _trigger_fire_mage_blast(unit: CardInstance, for_player: bool, slot_idx: int) -> void:
	var blast_dmg: int = maxi(3, get_effective_spell_power(unit))
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_idx, blast_dmg, "fire_mage_charge"))
	for enemy in opp_board:
		if enemy != null and enemy.current_health > 0 and not _is_unit_dormant(enemy):
			_deal_damage_to_unit(unit, enemy, blast_dmg, for_player, true)
	_damage_hero(not for_player, blast_dmg)
	run_death_reaper()


func _process_hand_curses_turn_start(for_player: bool) -> void:
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var total_curse_dmg: int = 0
	for card in hand:
		if card == null:
			continue
		if card.is_curse or _has_prop(card, "abyssal_curse_token") or _has_prop(card, "abyssal_curse"):
			var dmg: int = maxi(1, _get_prop_value(card, "abyssal_curse", _get_prop_value(card, "abyssal_curse_token", 2)))
			total_curse_dmg += dmg
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, card.instance_id, -1, -1, dmg, "abyssal_curse"))
	if total_curse_dmg > 0:
		_damage_hero(for_player, total_curse_dmg)
		run_death_reaper()


func _process_environment_turn(for_player: bool) -> void:
	var target_half_env: ZoneEffect = state.enemy_half_env if for_player else state.player_half_env
	var target_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	var own_half_env: ZoneEffect = state.player_half_env if for_player else state.enemy_half_env
	var own_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board

	if target_half_env != null and target_half_env.owner_is_player == for_player:
		var dmg: int = maxi(1, target_half_env.power)
		var hit_any: bool = false
		for u in target_board:
			if u != null and u.current_health > 0 and not _is_unit_dormant(u):
				hit_any = true
				_deal_damage_to_unit(null, u, dmg, for_player, false)
		if hit_any:
			commands.append(VisualCommand.make(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, dmg, target_half_env.id))
			run_death_reaper()

	if own_half_env != null and own_half_env.owner_is_player == for_player:
		var pwr: int = maxi(1, own_half_env.power)
		if own_half_env.effect_id == "ally_heal" or own_half_env.effect_id == "gluttony_feast":
			for u in own_board:
				if u != null and u.current_health > 0 and not _is_unit_dormant(u):
					_heal_unit(u, pwr, for_player)
			commands.append(VisualCommand.make(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, pwr, own_half_env.id))
		elif own_half_env.effect_id == "ally_buff" or own_half_env.effect_id == "wrath_surge":
			for u in own_board:
				if u != null and u.current_health > 0 and not _is_unit_dormant(u):
					u.current_attack += pwr
					u.current_health += pwr
					u.max_health += pwr
			commands.append(VisualCommand.make(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, pwr, own_half_env.id))

	if state.player_half_env != null and state.player_half_env.owner_is_player == for_player:
		state.player_half_env.remaining_turns -= 1
		if state.player_half_env.remaining_turns <= 0:
			var old_id: String = state.player_half_env.id
			state.player_half_env = null
			commands.append(VisualCommand.make(VisualCommand.Type.ENV_EXPIRED, true, -1, -1, -1, 0, old_id))

	if state.enemy_half_env != null and state.enemy_half_env.owner_is_player == for_player:
		state.enemy_half_env.remaining_turns -= 1
		if state.enemy_half_env.remaining_turns <= 0:
			var old_id: String = state.enemy_half_env.id
			state.enemy_half_env = null
			commands.append(VisualCommand.make(VisualCommand.Type.ENV_EXPIRED, false, -1, -1, -1, 0, old_id))

	_advance_env_progress_for_side(for_player, ZoneEffect.ConditionType.TURNS_PASSED, 1)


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
			commands.append(VisualCommand.make(VisualCommand.Type.DECK_RESHUFFLED, for_player))

		var def: CardDefinition = deck.pop_back()
		if def == null:
			push_warning("ActionSystem.draw_card: обнаружена пустая запись (def == null) в колоде.")
			continue

		if def.has_tag("cast_when_drawn") or def.has_tag("cast_when_drawn_token"):
			_trigger_cast_when_drawn_trap(def, for_player)
			continue

		if hand.size() >= state.config.hand_limit:
			discard.append(def)
			commands.append(VisualCommand.make(VisualCommand.Type.CARD_BURNED, for_player, -1, -1, -1, 0, def.id))
			return

		var spell: SpellDefinition = _build_bound_spell(def)
		var inst := CardInstance.create_creature(state.allocate_id(), def, for_player, spell)
		hand.append(inst)
		commands.append(VisualCommand.make(VisualCommand.Type.CARD_DRAWN, for_player, inst.instance_id, -1, -1, 0, def.id))
		return


func _trigger_cast_when_drawn_trap(def: CardDefinition, for_player: bool) -> void:
	var dmg: int = maxi(2, def.attack)
	var trap_id: String = def.id if def.id != "" else "soul_agony"
	commands.append(VisualCommand.make(VisualCommand.Type.TRAP_TRIGGERED, for_player, -1, -1, -1, dmg, trap_id))
	_damage_hero(for_player, dmg)
	run_death_reaper()


func _add_curse_to_hand(target_is_player: bool, dmg: int = 2) -> void:
	var hand: Array[CardInstance] = state.player_hand if target_is_player else state.enemy_hand
	if hand.size() >= state.config.hand_limit:
		return
	var curse_def := CardDefinition.new()
	curse_def.id = "abyssal_curse"
	curse_def.name_key = "CARD_ABYSSAL_CURSE"
	curse_def.desc_key = "CARD_ABYSSAL_CURSE_DESC"
	curse_def.mana_cost = 2
	curse_def.attack = 0
	curse_def.health = 1
	curse_def.tags = ["abyssal_curse_%d" % maxi(1, dmg)]
	var curse_inst := CardInstance.create_creature(state.allocate_id(), curse_def, target_is_player, null)
	curse_inst.is_curse = true
	hand.append(curse_inst)
	commands.append(VisualCommand.make(VisualCommand.Type.CURSE_ADDED, target_is_player, curse_inst.instance_id, -1, -1, dmg, "abyssal_curse"))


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
	commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana))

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
	commands.append(VisualCommand.make(VisualCommand.Type.CREATURE_SUMMONED, for_player, card.instance_id, -1, slot_index, 0, def_id))

	_process_corrupt_in_hand(for_player, spent_mana)
	if not card.is_dormant():
		_trigger_on_play(card, for_player, slot_idx_safe(slot_index, board.size()), was_combo)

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
	commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana))

	hand.remove_at(hand_index)
	_cards_played_this_turn[for_player] = int(_cards_played_this_turn.get(for_player, 0)) + 1
	state.cards_played_this_turn += 1

	target.current_attack += maxi(0, card.current_attack)
	target.current_health += maxi(0, card.current_health)
	target.max_health += maxi(0, card.max_health)
	target.merge_tags_from(card.active_tags)

	var trigger_tag: String = "absorb" if _has_prop(card, "absorb") else "magnetic"
	commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, target.instance_id, -1, slot_index, card.current_attack, trigger_tag))
	_process_corrupt_in_hand(for_player, spent_mana)
	run_death_reaper()
	return true


func _process_corrupt_in_hand(for_player: bool, played_mana_cost: int) -> void:
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	for c in hand:
		if c == null or c.is_corrupted:
			continue
		if _has_prop(c, "corrupt") and played_mana_cost > c.current_mana_cost:
			c.is_corrupted = true
			var bonus: int = maxi(2, _get_prop_value(c, "corrupt", 2))
			c.current_attack += bonus
			c.current_health += bonus
			c.max_health += bonus
			commands.append(VisualCommand.make(VisualCommand.Type.CARD_CORRUPTED, for_player, c.instance_id, -1, -1, bonus, "corrupt"))


func _trigger_on_play(unit: CardInstance, for_player: bool, slot_index: int, was_combo: bool) -> void:
	if unit == null:
		return
	var my_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	var rem_mana: int = state.player_mana if for_player else state.enemy_mana
	var max_mana: int = state.player_max_mana if for_player else state.enemy_max_mana

	## 1. Combo (Серия приёмов)
	if was_combo and _has_prop(unit, "combo"):
		var combo_val: int = maxi(1, _get_prop_value(unit, "combo", 1))
		unit.current_attack += combo_val
		unit.current_health += combo_val
		unit.max_health += combo_val
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, combo_val, "combo"))

	## 2. Finale (Финал — вся мана потрачена до 0)
	if rem_mana == 0 and _has_prop(unit, "finale"):
		var fin_val: int = maxi(2, _get_prop_value(unit, "finale", 2))
		unit.current_attack += fin_val
		unit.current_health += fin_val
		unit.max_health += fin_val
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, fin_val, "finale"))

	## 3. Manathirst (Жажда маны X)
	if _has_prop(unit, "manathirst"):
		var req_mana: int = maxi(1, _get_prop_value(unit, "manathirst", 4))
		if max_mana >= req_mana:
			unit.current_attack += 2
			unit.current_health += 2
			unit.max_health += 2
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, req_mana, "manathirst"))

	## 4. Overload (Перегрузка)
	if _has_prop(unit, "overload"):
		var lock_amt: int = maxi(1, _get_prop_value(unit, "overload", 1))
		_locked_mana[for_player] = int(_locked_mana.get(for_player, 0)) + lock_amt
		if for_player:
			state.player_locked_mana = int(_locked_mana[for_player])
		else:
			state.enemy_locked_mana = int(_locked_mana[for_player])
		commands.append(VisualCommand.make(VisualCommand.Type.MANA_LOCKED_CHANGED, for_player, unit.instance_id, -1, slot_index, int(_locked_mana[for_player]), "overload"))

	## 5. Invest / Future Mana (Инвестиция — переносит неиспользованную ману до лимита тега)
	if _has_prop(unit, "invest") or _has_prop(unit, "future_mana"):
		var inv_cap: int = maxi(1, _get_prop_value(unit, "invest", _get_prop_value(unit, "future_mana", 1)))
		if rem_mana > 0:
			var carried: int = mini(rem_mana, inv_cap)
			_next_turn_bonus_mana[for_player] = int(_next_turn_bonus_mana.get(for_player, 0)) + carried
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, carried, "invest"))

	## 6. Adj_buff (Усиление соседей — ключ TraitRegistry: "adj_buff")
	if _has_prop(unit, "adj_buff") or _has_prop(unit, "adjacent_buff"):
		var buff_val: int = maxi(1, _get_prop_value(unit, "adj_buff", _get_prop_value(unit, "adjacent_buff", 1)))
		var buffed_any: bool = false
		for offset in [-1, 1]:
			var adj_idx: int = slot_index + offset
			if adj_idx >= 0 and adj_idx < my_board.size():
				var ally: CardInstance = my_board[adj_idx]
				if ally != null and ally.current_health > 0 and not _is_unit_dormant(ally):
					ally.current_attack += buff_val
					ally.current_health += buff_val
					ally.max_health += buff_val
					buffed_any = true
		if buffed_any:
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, buff_val, "adj_buff"))

	## 7. Devour (Пожирание слабейшего врага — ключ TraitRegistry: "devour")
	if _has_prop(unit, "devour") or _has_prop(unit, "devour_weaker"):
		var weakest_enemy: CardInstance = null
		for enemy in opp_board:
			if enemy != null and enemy.current_health > 0 and not _is_unit_dormant(enemy):
				if weakest_enemy == null or enemy.current_health < weakest_enemy.current_health:
					weakest_enemy = enemy
		if weakest_enemy != null:
			var gain_atk: int = maxi(0, weakest_enemy.current_attack)
			var gain_hp: int = maxi(1, weakest_enemy.current_health)
			weakest_enemy.current_health = 0
			unit.current_attack += gain_atk
			unit.current_health += gain_hp
			unit.max_health += gain_hp
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, weakest_enemy.instance_id, slot_index, gain_hp, "devour"))

	## 8. Sacrifice (Жертвоприношение слабейшего союзника — ключ TraitRegistry: "sacrifice")
	if _has_prop(unit, "sacrifice") or _has_prop(unit, "sacrifice_buff"):
		var sac_bonus: int = maxi(1, _get_prop_value(unit, "sacrifice", _get_prop_value(unit, "sacrifice_buff", 2)))
		var weakest_ally: CardInstance = null
		for idx in range(my_board.size()):
			if idx == slot_index:
				continue
			var ally: CardInstance = my_board[idx]
			if ally != null and ally.current_health > 0 and not _is_unit_dormant(ally):
				if weakest_ally == null or ally.current_health < weakest_ally.current_health:
					weakest_ally = ally
		if weakest_ally != null:
			var sac_atk: int = maxi(0, weakest_ally.current_attack) + sac_bonus
			var sac_hp: int = maxi(0, weakest_ally.current_health) + sac_bonus
			weakest_ally.current_health = 0
			unit.current_attack += sac_atk
			unit.current_health += sac_hp
			unit.max_health += sac_hp
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, weakest_ally.instance_id, slot_index, sac_bonus, "sacrifice"))

	## 9. Lucifer Pride (Гордыня Люцифера — ключ TraitRegistry: "lucifer_pride")
	if _has_prop(unit, "lucifer_pride") or _has_prop(unit, "lucifer_absorb"):
		var pride_atk: int = 0
		var pride_hp: int = 0
		for idx in range(my_board.size()):
			if idx == slot_index:
				continue
			var ally: CardInstance = my_board[idx]
			if ally != null and ally.current_health > 0 and not _is_unit_dormant(ally):
				pride_atk += maxi(0, ally.current_attack)
				pride_hp += maxi(0, ally.current_health)
				ally.current_health = 0
		if pride_atk > 0 or pride_hp > 0:
			unit.current_attack += pride_atk
			unit.current_health += pride_hp
			unit.max_health += pride_hp
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, pride_atk, "lucifer_pride"))

	## 10. Mirror (Зеркальная копия — ключ TraitRegistry: "mirror")
	if _has_prop(unit, "mirror") or _has_prop(unit, "mirror_copy"):
		var free_slot: int = -1
		for idx in range(my_board.size()):
			if my_board[idx] == null:
				free_slot = idx
				break
		if free_slot >= 0:
			var mirror_inst: CardInstance = unit.clone()
			mirror_inst.instance_id = state.allocate_id()
			mirror_inst.actions_left = 0
			mirror_inst.remove_tag("mirror")
			mirror_inst.remove_tag("mirror_copy")
			my_board[free_slot] = mirror_inst
			var mirror_def_id: String = mirror_inst.creature_def.id if mirror_inst.creature_def != null else ""
			commands.append(VisualCommand.make(VisualCommand.Type.CREATURE_SUMMONED, for_player, mirror_inst.instance_id, -1, free_slot, 0, mirror_def_id))
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, mirror_inst.instance_id, free_slot, 0, "mirror"))

	## 11. Stat Swap (Обмен атаки и здоровья)
	if _has_prop(unit, "stat_swap"):
		var old_atk: int = unit.current_attack
		unit.current_attack = maxi(0, unit.current_health)
		unit.current_health = maxi(1, old_atk)
		unit.max_health = maxi(unit.max_health, unit.current_health)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, 0, "stat_swap"))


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
	commands.append(VisualCommand.make(VisualCommand.Type.SPELL_CAST, for_player, caster.instance_id, target_id, caster_slot, power, sp.id))
	commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, rem_mana))

	_resolve_unit_spell(for_player, caster, sp, target_id, power)
	_advance_env_progress_for_side(for_player, ZoneEffect.ConditionType.SPELLS_CAST, 1)
	run_death_reaper()
	return true


func _resolve_unit_spell(for_player: bool, caster: CardInstance, sp: SpellDefinition, target_id: int, power: int) -> void:
	var effective_power: int = maxi(0, power)
	match sp.effect_type:
		SpellDefinition.EffectType.DAMAGE:
			if sp.target_type == SpellDefinition.TargetType.ALL_ENEMIES:
				var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
				var total_dealt: int = 0
				for enemy in opp_board:
					if enemy != null and enemy.current_health > 0 and not _is_unit_dormant(enemy):
						total_dealt += _apply_spell_damage_to_unit(for_player, caster, enemy, effective_power)
				_damage_hero(not for_player, effective_power)
				total_dealt += effective_power
				if total_dealt > 0 and caster.has_spell_lifesteal():
					_heal_unit(caster, total_dealt, for_player)
			else:
				var dealt: int = _apply_spell_damage_to_target(for_player, caster, target_id, effective_power)
				if dealt > 0 and caster.has_spell_lifesteal():
					_heal_unit(caster, dealt, for_player)
		SpellDefinition.EffectType.HEAL_LIFESTEAL:
			var dealt_ls: int = _apply_spell_damage_to_target(for_player, caster, target_id, effective_power)
			if dealt_ls > 0:
				_heal_hero(for_player, dealt_ls)
		SpellDefinition.EffectType.DRAW_CARDS:
			for _i in range(maxi(1, effective_power)):
				draw_card(for_player)
		SpellDefinition.EffectType.STUN_CONTROL:
			var unit: CardInstance = state.find_unit_by_id(target_id)
			if unit != null and not _is_unit_dormant(unit):
				unit.stun_turns_left = maxi(unit.stun_turns_left, 1)
				unit.actions_left = 0
		SpellDefinition.EffectType.BUFF_STATS:
			var ally: CardInstance = state.find_unit_by_id(target_id)
			if ally != null and not _is_unit_dormant(ally):
				ally.current_attack += effective_power
				ally.current_health += effective_power
				ally.max_health += effective_power


func _apply_spell_damage_to_target(for_player: bool, caster: CardInstance, target_id: int, amount: int) -> int:
	if target_id < 0:
		_damage_hero(not for_player, amount)
		return amount
	var unit: CardInstance = state.find_unit_by_id(target_id)
	if unit == null or _is_unit_dormant(unit):
		return 0
	return _apply_spell_damage_to_unit(for_player, caster, unit, amount)


func _apply_spell_damage_to_unit(for_player: bool, caster: CardInstance, unit: CardInstance, amount: int) -> int:
	var target_is_player_unit: bool = state.player_board.has(unit)
	var pre_hp: int = unit.current_health
	var actual: int = _deal_damage_to_unit(caster, unit, amount, for_player, true)
	if actual > 0:
		if caster != null and caster.has_spell_poisonous() and unit.current_health > 0:
			unit.current_health = 0
		if target_is_player_unit != for_player:
			_on_damage_to_enemy_units(for_player, actual)
		_check_kill_triggers_from_damage(caster, unit, pre_hp, actual, for_player)
	return actual


## ============================================================================
## АТАКА СУЩЕСТВАМИ И БОЕВЫЕ ТРИГГЕРЫ
## ============================================================================

func attack(for_player: bool, attacker_slot: int, target_slot: int) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var my_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	if attacker_slot < 0 or attacker_slot >= my_board.size():
		return false
	var attacker: CardInstance = my_board[attacker_slot]
	if attacker == null or attacker.actions_left <= 0 or attacker.is_stunned or _is_unit_dormant(attacker) or attacker.current_attack <= 0:
		return false

	## Rush (Натиск): в ход выхода нельзя бить вражеского героя
	if target_slot < 0 and attacker.turns_on_board == 0 and attacker.has_rush() and not attacker.has_charge():
		return false

	var has_taunt: bool = false
	for u in opp_board:
		if u != null and u.has_taunt():
			has_taunt = true
			break

	if target_slot < 0:
		if has_taunt:
			return false
		_break_stealth(attacker, for_player)
		attacker.actions_left -= 1
		var hero_dmg: int = attacker.current_attack
		commands.append(VisualCommand.make(VisualCommand.Type.ATTACK_EXECUTED, for_player, attacker.instance_id, -1, -1, hero_dmg))
		_damage_hero(not for_player, hero_dmg)
		if attacker.has_lifesteal() and hero_dmg > 0:
			_heal_hero(for_player, hero_dmg)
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
	commands.append(VisualCommand.make(VisualCommand.Type.ATTACK_EXECUTED, for_player, attacker.instance_id, defender.instance_id, target_slot, dmg_to_defender))

	var def_pre_hp: int = defender.current_health
	var actual_to_def: int = _deal_damage_to_unit(attacker, defender, dmg_to_defender, for_player, true)
	if actual_to_def > 0:
		_on_damage_to_enemy_units(for_player, actual_to_def)
		if attacker.has_lifesteal():
			_heal_hero(for_player, actual_to_def)
		if attacker.has_poisonous() and defender.current_health > 0:
			defender.current_health = 0
		_check_kill_triggers_from_damage(attacker, defender, def_pre_hp, actual_to_def, for_player)

	## Cleave (Рассечение — урон соседним врагам)
	if attacker.has_cleave():
		for offset in [-1, 1]:
			var adj_slot: int = target_slot + offset
			if adj_slot >= 0 and adj_slot < opp_board.size():
				var cleave_target: CardInstance = opp_board[adj_slot]
				if cleave_target != null and cleave_target.current_health > 0 and not _is_unit_dormant(cleave_target):
					var cl_pre_hp: int = cleave_target.current_health
					var cl_actual: int = _deal_damage_to_unit(attacker, cleave_target, dmg_to_defender, for_player, true)
					if cl_actual > 0:
						_on_damage_to_enemy_units(for_player, cl_actual)
						if attacker.has_poisonous() and cleave_target.current_health > 0:
							cleave_target.current_health = 0
						_check_kill_triggers_from_damage(attacker, cleave_target, cl_pre_hp, cl_actual, for_player)

	## Ответный удар защитника
	if dmg_to_attacker > 0:
		var actual_to_atk: int = _deal_damage_to_unit(defender, attacker, dmg_to_attacker, not for_player, false)
		if actual_to_atk > 0:
			_on_damage_to_enemy_units(not for_player, actual_to_atk)
			if defender.has_lifesteal():
				_heal_hero(not for_player, actual_to_atk)
			if defender.has_poisonous() and attacker.current_health > 0:
				attacker.current_health = 0

	run_death_reaper()
	return true


func _check_kill_triggers_from_damage(killer: CardInstance, victim: CardInstance, pre_hp: int, actual_dmg: int, killer_is_player: bool) -> void:
	if killer == null or victim == null or victim.current_health > 0:
		return
	var excess: int = actual_dmg - maxi(0, pre_hp)
	if excess > 0 and killer.has_overkill():
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, killer_is_player, killer.instance_id, -1, -1, excess, "overkill"))
		_damage_hero(not killer_is_player, excess)
	elif excess == 0 and killer.has_honorable_kill():
		killer.spell_cooldown_left = 0
		if killer_is_player:
			state.player_mana = mini(state.player_mana + 1, state.config.max_mana_cap)
		else:
			state.enemy_mana = mini(state.enemy_mana + 1, state.config.max_mana_cap)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, killer_is_player, killer.instance_id, -1, -1, 1, "honorable_kill"))
		commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, killer_is_player, -1, -1, -1, state.player_mana if killer_is_player else state.enemy_mana))


func _deal_damage_to_unit(_source: CardInstance, target: CardInstance, amount: int, attacker_is_player: bool, emit_damage_cmd: bool) -> int:
	if target == null or amount <= 0 or _is_unit_dormant(target):
		return 0
	var target_is_player: bool = state.player_board.has(target)
	var actual: int = target.take_damage(amount)
	if actual == 0:
		commands.append(VisualCommand.make(VisualCommand.Type.SHIELD_BROKEN, target_is_player, -1, target.instance_id))
		return 0

	if emit_damage_cmd:
		commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, attacker_is_player, -1, target.instance_id, -1, actual))

	if target.current_health > 0:
		_trigger_on_damage_survived(target, target_is_player)
	return actual


func _trigger_on_damage_survived(unit: CardInstance, owner_is_player: bool) -> void:
	if unit == null or unit.current_health <= 0:
		return

	## Frenzy (Бешенство — одноразовый триггер при выживании после урона)
	if unit.has_frenzy() and not unit.frenzy_triggered:
		unit.frenzy_triggered = true
		var frenzy_bonus: int = maxi(2, _get_prop_value(unit, "frenzy", 2))
		unit.current_attack += frenzy_bonus
		unit.spell_cooldown_left = 0
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, frenzy_bonus, "frenzy"))

	## Enrage (Исступление — постоянный рост атаки от урона, ключ TraitRegistry: "enrage")
	if _has_prop(unit, "enrage") or _has_prop(unit, "damage_grow"):
		var enrage_bonus: int = maxi(1, _get_prop_value(unit, "enrage", _get_prop_value(unit, "damage_grow", 1)))
		unit.current_attack += enrage_bonus
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, enrage_bonus, "enrage"))


func _heal_unit(unit: CardInstance, amount: int, owner_is_player: bool) -> void:
	if unit == null or unit.current_health <= 0 or _is_unit_dormant(unit):
		return
	var missing: int = maxi(0, unit.max_health - unit.current_health)
	var actual_heal: int = mini(maxi(0, amount), missing)
	var overflow: int = maxi(0, amount - missing)
	if actual_heal > 0:
		unit.current_health += actual_heal
		commands.append(VisualCommand.make(VisualCommand.Type.HEAL_APPLIED, owner_is_player, -1, unit.instance_id, -1, actual_heal))
	if overflow > 0 and unit.has_overheal():
		var oh_bonus: int = maxi(1, _get_prop_value(unit, "overheal", 1))
		unit.current_attack += oh_bonus
		unit.max_health += oh_bonus
		unit.current_health += oh_bonus
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, oh_bonus, "overheal"))


## ============================================================================
## ОКРУЖЕНИЯ (АЛТАРЬ)
## ============================================================================

func activate_prepared_environment(for_player: bool) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var prep: ZoneEffect = state.player_prepared_env if for_player else state.enemy_prepared_env
	if prep == null or not prep.is_ready_to_activate():
		return false
	prep.current_progress = 0

	var env_copy: ZoneEffect = prep.clone_runtime()
	env_copy.owner_is_player = for_player
	env_copy.remaining_turns = maxi(1, env_copy.duration_turns)

	if env_copy.replace_mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY:
		if for_player:
			state.player_half_env = env_copy
		else:
			state.enemy_half_env = env_copy
	else:
		state.player_half_env = env_copy.clone_runtime()
		state.enemy_half_env = env_copy.clone_runtime()

	commands.append(VisualCommand.make(VisualCommand.Type.ENV_ACTIVATED, for_player, -1, -1, -1, env_copy.remaining_turns, env_copy.id))
	return true


func _advance_env_progress_for_side(for_player: bool, cond_type: ZoneEffect.ConditionType, amount: int) -> void:
	if amount <= 0 or not state.can_accumulate_env_progress(for_player):
		return
	var prep: ZoneEffect = state.player_prepared_env if for_player else state.enemy_prepared_env
	if prep != null and prep.condition_type == cond_type:
		prep.register_progress(amount)
		commands.append(VisualCommand.make(VisualCommand.Type.ENV_PROGRESS, for_player, -1, -1, -1, prep.current_progress))


func _on_damage_to_enemy_units(attacker_is_player: bool, amount: int) -> void:
	_advance_env_progress_for_side(attacker_is_player, ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS, amount)


func _on_unit_killed(killer_is_player: bool) -> void:
	_advance_env_progress_for_side(killer_is_player, ZoneEffect.ConditionType.ENEMY_KILLS, 1)


## ============================================================================
## ЖНЕЦ СМЕРТИ, ПЕРЕРОЖДЕНИЕ (REBORN), ХРИПЫ И НАСЫЩЕНИЕ (INFUSE)
## ============================================================================

func run_death_reaper() -> void:
	var any_died: bool = true
	while any_died:
		any_died = false
		for side in [true, false]:
			var board: Array[CardInstance] = state.player_board if side else state.enemy_board
			var discard: Array[CardDefinition] = state.player_discard if side else state.enemy_discard
			for i in range(board.size()):
				var u: CardInstance = board[i]
				if u != null and u.current_health <= 0:
					any_died = true
					_on_unit_killed(not side)
					_on_friendly_unit_died(u, side)

					## Перерождение (Reborn): скрывает иконку reborn и сбрасывает атаку до базовой
					if (u.has_reborn or u.has_tag("reborn") or u.has_tag("phoenix_rebirth")) and not u.reborn_used:
						u.reset_for_rebirth()
						commands.append(VisualCommand.make(VisualCommand.Type.UNIT_REBORN, side, u.instance_id, -1, i, 1, "reborn"))
						continue

					if u.creature_def != null:
						discard.append(u.creature_def)
					board[i] = null
					commands.append(VisualCommand.make(VisualCommand.Type.UNIT_DIED, side, u.instance_id, -1, i))
					_trigger_deathrattle(u, side)

	if not state.game_over and (state.player_hp <= 0 or state.enemy_hp <= 0):
		state.game_over = true
		state.player_won = state.enemy_hp <= 0 and state.player_hp > 0
		commands.append(VisualCommand.make(VisualCommand.Type.GAME_OVER, state.player_won))


func _on_friendly_unit_died(dead_unit: CardInstance, owner_is_player: bool) -> void:
	_friendly_deaths_total[owner_is_player] = int(_friendly_deaths_total.get(owner_is_player, 0)) + 1

	## Насыщение (Infuse) карт в руке владельца
	var hand: Array[CardInstance] = state.player_hand if owner_is_player else state.enemy_hand
	for c in hand:
		if c == null or c.is_infused:
			continue
		if _has_prop(c, "infuse"):
			var req: int = maxi(1, _get_prop_value(c, "infuse", 2))
			c.infuse_progress += 1
			if c.infuse_progress >= req:
				c.is_infused = true
				c.current_attack += 2
				c.current_health += 2
				c.max_health += 2
				commands.append(VisualCommand.make(VisualCommand.Type.CARD_INFUSED, owner_is_player, c.instance_id, -1, -1, c.infuse_progress, "infused"))
			else:
				commands.append(VisualCommand.make(VisualCommand.Type.CARD_INFUSED, owner_is_player, c.instance_id, -1, -1, c.infuse_progress, "infuse"))

	## Пассивный рост Гордыни Люцифера на столе при гибели союзника
	var board: Array[CardInstance] = state.player_board if owner_is_player else state.enemy_board
	for ally in board:
		if ally != null and ally != dead_unit and ally.current_health > 0 and not _is_unit_dormant(ally):
			if _has_prop(ally, "lucifer_pride") or _has_prop(ally, "lucifer_absorb"):
				ally.current_attack += 1
				ally.current_health += 1
				ally.max_health += 1
				commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, ally.instance_id, -1, -1, 1, "lucifer_pride"))


func _trigger_deathrattle(unit: CardInstance, owner_is_player: bool) -> void:
	if unit == null:
		return
	if _has_prop(unit, "deathrattle_draw"):
		var draw_cnt: int = maxi(1, _get_prop_value(unit, "deathrattle_draw", 1))
		commands.append(VisualCommand.make(VisualCommand.Type.DEATHRATTLE_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, draw_cnt, "deathrattle_draw"))
		for _i in range(draw_cnt):
			draw_card(owner_is_player)

	## Предсмертный бафф стола (ключ TraitRegistry: "death_buff")
	if _has_prop(unit, "death_buff") or _has_prop(unit, "death_buff_board"):
		var buff_val: int = maxi(1, _get_prop_value(unit, "death_buff", _get_prop_value(unit, "death_buff_board", 1)))
		var board: Array[CardInstance] = state.player_board if owner_is_player else state.enemy_board
		var buffed_any: bool = false
		for ally in board:
			if ally != null and ally.current_health > 0 and not _is_unit_dormant(ally):
				ally.current_attack += buff_val
				ally.current_health += buff_val
				ally.max_health += buff_val
				buffed_any = true
		if buffed_any:
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, buff_val, "death_buff"))


## ============================================================================
## УРОН И ЛЕЧЕНИЕ ГЕРОЕВ + ПРОВЕРКА ЦЕЛЕЙ ЗАКЛИНАНИЙ
## ============================================================================

func _damage_hero(target_is_player: bool, amount: int) -> void:
	if amount <= 0:
		return
	if target_is_player:
		state.player_hp -= amount
	else:
		state.enemy_hp -= amount
	commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, not target_is_player, -1, -1, -1, amount))


func _heal_hero(for_player: bool, amount: int) -> void:
	if amount <= 0:
		return
	if for_player:
		state.player_hp = mini(state.player_hp + amount, state.config.player_start_hp)
	else:
		state.enemy_hp = mini(state.enemy_hp + amount, state.enemy_max_hp)
	commands.append(VisualCommand.make(VisualCommand.Type.HEAL_APPLIED, for_player, -1, -1, -1, amount))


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
