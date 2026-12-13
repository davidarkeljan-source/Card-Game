class_name ActionSystem
extends RefCounted

var state: BattleState
var spell_db: Dictionary = {}
var commands: Array[VisualCommand] = []

## Внутренние трекеры партии (не зависят от наличия полей в BattleState/CardInstance, но синхронизируются с ними)
var _locked_mana: Dictionary = { true: 0, false: 0 }
var _next_turn_bonus_mana: Dictionary = { true: 0, false: 0 }
var _cards_played_this_turn: Dictionary = { true: 0, false: 0 }
var _friendly_deaths_total: Dictionary = { true: 0, false: 0 }
var _unit_runtime: Dictionary = {} ## instance_id -> Dictionary рантайм-флагов свойства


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
## УНИВЕРСАЛЬНЫЙ ДОСТУП К СВОЙСТВАМ И РАНТАЙМ-СОСТОЯНИЮ КАРТЫ
## ============================================================================

func _get_rt(unit: CardInstance) -> Dictionary:
	if unit == null:
		return {}
	if not _unit_runtime.has(unit.instance_id):
		var rt: Dictionary = {
			"extra_props": [],
			"frenzy_used": false,
			"reborn_used": false,
			"dormant_left": 0,
			"is_stealthed": false,
			"rebirth_stage": 0,
			"fire_mage_charging": false,
			"fire_mage_spent": false,
			"is_curse": false,
			"is_trap": false,
			"infuse_progress": 0,
			"is_corrupted": false
		}
		if unit.creature_def != null:
			var dormant_turns: int = _get_raw_prop_int(unit.creature_def, "dormant", 0)
			if dormant_turns > 0:
				rt["dormant_left"] = dormant_turns
			if _raw_has_prop(unit.creature_def, "stealth"):
				rt["is_stealthed"] = true
			if _raw_has_prop(unit.creature_def, "fire_mage_charge"):
				rt["fire_mage_charging"] = true
			if _raw_has_prop(unit.creature_def, "abyssal_curse_token"):
				rt["is_curse"] = true
			if _raw_has_prop(unit.creature_def, "cast_when_drawn_token"):
				rt["is_trap"] = true
		_unit_runtime[unit.instance_id] = rt
		_sync_rt_to_instance(unit, rt)
	return _unit_runtime[unit.instance_id] as Dictionary


func _sync_rt_to_instance(unit: CardInstance, rt: Dictionary) -> void:
	if unit == null:
		return
	var stealth_flag: bool = bool(rt.get("is_stealthed", false))
	unit.has_stealth = stealth_flag
	if "dormant_turns_left" in unit:
		unit.set("dormant_turns_left", int(rt.get("dormant_left", 0)))
	if "is_stealthed" in unit:
		unit.set("is_stealthed", stealth_flag)
	if "frenzy_triggered" in unit:
		unit.set("frenzy_triggered", bool(rt.get("frenzy_used", false)))
	if "rebirth_stage" in unit:
		unit.set("rebirth_stage", int(rt.get("rebirth_stage", 0)))
	if "runtime_abilities" in unit:
		unit.set("runtime_abilities", (rt.get("extra_props", []) as Array).duplicate())


func _collect_prop_tokens(def: CardDefinition) -> Array[String]:
	var out: Array[String] = []
	if def == null:
		return out
	for a in def.ability_ids:
		out.append(str(a))
	for t in def.tags:
		if not out.has(str(t)):
			out.append(str(t))
	return out


func _matches_prop_token(token: String, prop_name: String) -> bool:
	if token == prop_name:
		return true
	if token.begins_with(prop_name + ":"):
		return true
	if token.begins_with(prop_name + "_"):
		var suffix: String = token.substr(prop_name.length() + 1)
		return suffix.is_valid_int()
	return false


func _extract_prop_int(token: String, prop_name: String, default_val: int) -> int:
	if token == prop_name:
		return default_val
	if token.begins_with(prop_name + ":") or token.begins_with(prop_name + "_"):
		var suffix: String = token.substr(prop_name.length() + 1)
		if suffix.is_valid_int():
			return int(suffix)
		return default_val
	return 0


func _raw_has_prop(def: CardDefinition, prop_name: String) -> bool:
	for token in _collect_prop_tokens(def):
		if _matches_prop_token(token, prop_name):
			return true
	return false


func _get_raw_prop_int(def: CardDefinition, prop_name: String, default_val: int = 1) -> int:
	for token in _collect_prop_tokens(def):
		if _matches_prop_token(token, prop_name):
			return _extract_prop_int(token, prop_name, default_val)
	return 0


func _has_prop(unit: CardInstance, prop_name: String) -> bool:
	if unit == null:
		return false
	if unit.creature_def != null and _raw_has_prop(unit.creature_def, prop_name):
		return true
	var rt: Dictionary = _get_rt(unit)
	var extras: Array = rt.get("extra_props", [])
	for token_var in extras:
		if _matches_prop_token(str(token_var), prop_name):
			return true
	return false


func _get_prop_value(unit: CardInstance, prop_name: String, default_val: int = 1) -> int:
	if unit == null:
		return 0
	var rt: Dictionary = _get_rt(unit)
	var extras: Array = rt.get("extra_props", [])
	for token_var in extras:
		var token: String = str(token_var)
		if _matches_prop_token(token, prop_name):
			return _extract_prop_int(token, prop_name, default_val)
	if unit.creature_def != null:
		return _get_raw_prop_int(unit.creature_def, prop_name, default_val)
	return 0


func _grant_prop(unit: CardInstance, prop_token: String) -> bool:
	if unit == null or prop_token.is_empty():
		return false
	var base_name: String = prop_token.split(":")[0]
	if _has_prop(unit, base_name):
		return false
	var rt: Dictionary = _get_rt(unit)
	var extras: Array = rt.get("extra_props", [])
	extras.append(prop_token)
	rt["extra_props"] = extras
	if base_name == "divine_shield":
		unit.has_divine_shield = true
	elif base_name == "stealth":
		rt["is_stealthed"] = true
	elif base_name == "reborn":
		unit.has_reborn = true
	elif base_name == "rush" or base_name == "rush_attack" or base_name == "charge":
		if unit.turns_on_board == 0 and unit.actions_left <= 0:
			unit.actions_left = unit.get_max_actions_per_turn()
	_sync_rt_to_instance(unit, rt)
	return true


func _is_unit_dormant(unit: CardInstance) -> bool:
	if unit == null:
		return false
	var rt: Dictionary = _get_rt(unit)
	return int(rt.get("dormant_left", 0)) > 0


func _is_unit_stealthed(unit: CardInstance) -> bool:
	if unit == null:
		return false
	var rt: Dictionary = _get_rt(unit)
	return bool(rt.get("is_stealthed", false))


func _break_stealth(unit: CardInstance, for_player: bool) -> void:
	if unit == null:
		return
	var rt: Dictionary = _get_rt(unit)
	if bool(rt.get("is_stealthed", false)):
		rt["is_stealthed"] = false
		_sync_rt_to_instance(unit, rt)
		commands.append(VisualCommand.make(VisualCommand.Type.STEALTH_BROKEN, for_player, unit.instance_id))


func _has_spell_rush_prop(unit: CardInstance) -> bool:
	return _has_prop(unit, "spell_rush") or _has_prop(unit, "rush_spell") or _has_prop(unit, "quickcast")


## ============================================================================
## ПРАВИЛА АКТИВАЦИИ И ЭСКАЛАЦИИ ЗАКЛИНАНИЙ
## ============================================================================

func can_unit_cast_spell(unit: CardInstance, available_mana: int) -> bool:
	if unit == null or unit.bound_spell == null:
		return false
	if unit.is_stunned or _is_unit_dormant(unit):
		return false
	var rt: Dictionary = _get_rt(unit)
	if bool(rt.get("fire_mage_spent", false)):
		return false
	if unit.turns_on_board <= 0 and not _has_spell_rush_prop(unit):
		return false
	return unit.spell_cooldown_left <= 0 and unit.bound_spell.mana_cost <= available_mana


func get_effective_spell_power(unit: CardInstance) -> int:
	if unit == null or unit.bound_spell == null:
		return 0
	var sp: SpellDefinition = unit.bound_spell
	var unlock_turn: int = 0 if _has_spell_rush_prop(unit) else 1
	var active_turns: int = maxi(0, unit.turns_on_board - unlock_turn)
	var effective_turns: int = clampi(active_turns, 0, sp.max_escalation_turns)
	var level_bonus: int = maxi(0, sp.spell_level - 1)
	var step_ratio: float = maxf(0.0, sp.escalation_multiplier - 1.0)
	var linear_bonus: int = roundi(float(sp.base_power) * step_ratio * float(effective_turns))
	return sp.base_power + level_bonus + linear_bonus


## ============================================================================
## НАЧАЛО И КОНЕЦ ХОДА
## ============================================================================

func start_turn(for_player: bool) -> void:
	if state.game_over:
		return
	state.is_player_turn = for_player
	_cards_played_this_turn[for_player] = 0

	var locked: int = int(_locked_mana.get(for_player, 0))
	var bonus_next: int = int(_next_turn_bonus_mana.get(for_player, 0))
	_locked_mana[for_player] = 0
	_next_turn_bonus_mana[for_player] = 0

	if for_player:
		state.turn_number += 1
		state.player_max_mana = mini(state.player_max_mana + 1, state.config.max_mana_cap) if state.turn_number > 1 else state.config.start_mana
		state.player_mana = clampi(state.player_max_mana - locked + bonus_next, 0, state.config.max_mana_cap)
	else:
		state.enemy_max_mana = mini(state.enemy_max_mana + 1, state.config.max_mana_cap) if state.turn_number > 1 else state.config.start_mana
		state.enemy_mana = clampi(state.enemy_max_mana - locked + bonus_next, 0, state.config.max_mana_cap)

	if "player_locked_mana" in state and for_player:
		state.set("player_locked_mana", 0)
	if "enemy_locked_mana" in state and not for_player:
		state.set("enemy_locked_mana", 0)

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
		var rt: Dictionary = _get_rt(unit)

		## Обработка Спячки (Dormant)
		var dormant_left: int = int(rt.get("dormant_left", 0))
		if dormant_left > 0:
			dormant_left -= 1
			rt["dormant_left"] = dormant_left
			_sync_rt_to_instance(unit, rt)
			if dormant_left == 0:
				_on_dormant_awaken(unit, for_player, slot_idx)
			else:
				unit.actions_left = 0
				continue

		## Обработка Огненной чародейки (подготовка фаербола на следующий ход)
		if bool(rt.get("fire_mage_charging", false)) and not bool(rt.get("fire_mage_spent", false)):
			rt["fire_mage_charging"] = false
			rt["fire_mage_spent"] = true
			unit.current_attack = 0
			_sync_rt_to_instance(unit, rt)
			_trigger_fire_mage_blast(unit, for_player, slot_idx)
			if state.game_over:
				return

		if bool(rt.get("fire_mage_spent", false)):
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


func _process_hand_curses_turn_start(for_player: bool) -> void:
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var total_curse_dmg: int = 0
	for card in hand:
		if card == null:
			continue
		var rt: Dictionary = _get_rt(card)
		if bool(rt.get("is_curse", false)) or _has_prop(card, "abyssal_curse_token"):
			var dmg: int = maxi(1, _get_prop_value(card, "abyssal_curse_token", 2))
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

func draw_card(for_player: bool) -> void:
	var deck: Array[CardDefinition] = state.player_deck if for_player else state.enemy_deck
	var discard: Array[CardDefinition] = state.player_discard if for_player else state.enemy_discard
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var def: CardDefinition = null
	while def == null:
		if deck.is_empty():
			if discard.is_empty():
				return
			deck.append_array(discard)
			discard.clear()
			deck.shuffle()
			commands.append(VisualCommand.make(VisualCommand.Type.DECK_RESHUFFLED, for_player))
		def = deck.pop_back()
		if def == null:
			push_warning("ActionSystem.draw_card: пропущена пустая запись (null) в колоде")
	if hand.size() >= state.config.hand_limit:
		discard.append(def)
		commands.append(VisualCommand.make(VisualCommand.Type.CARD_BURNED, for_player, -1, -1, -1, 0, def.id))
		return
	var spell: SpellDefinition = _resolve_unit_spell(def, for_player)
	var inst := CardInstance.create_creature(state.allocate_id(), def, for_player, spell)
	hand.append(inst)
	commands.append(VisualCommand.make(VisualCommand.Type.CARD_DRAWN, for_player, inst.instance_id, -1, -1, 0, def.id))


func _resolve_unit_spell(def: CardDefinition, for_player: bool) -> SpellDefinition:
	if def == null:
		return null
	var chosen_id: String = def.default_spell_id
	var level: int = maxi(1, def.bound_spell_level)
	if for_player and SaveManager != null and SaveManager.owned_creatures.has(def.id):
		var entry: Dictionary = SaveManager.owned_creatures[def.id]
		var eq: String = str(entry.get("equipped_spell_id", chosen_id))
		if not eq.is_empty():
			chosen_id = eq
		level = maxi(1, int(entry.get("spell_level", level)))
	if chosen_id.is_empty():
		return null
	var base_sp: SpellDefinition = spell_db.get(chosen_id, null)
	if base_sp == null:
		base_sp = GameData.get_spell(chosen_id)
	if base_sp == null:
		return null
	var copy: SpellDefinition = base_sp.duplicate()
	copy.spell_level = level
	return copy


func _give_curse_card_to_hand(target_is_player: bool, damage_per_turn: int = 2) -> void:
	var hand: Array[CardInstance] = state.player_hand if target_is_player else state.enemy_hand
	if hand.size() >= state.config.hand_limit:
		_damage_hero(target_is_player, damage_per_turn)
		run_death_reaper()
		return
	var curse_def := CardDefinition.new()
	curse_def.id = "ABYSSAL_CURSE"
	curse_def.name_key = "CARD_ABYSSAL_CURSE"
	curse_def.desc_key = "CARD_ABYSSAL_CURSE_DESC"
	curse_def.mana_cost = 2
	curse_def.attack = 0
	curse_def.health = 1
	curse_def.ability_ids = ["abyssal_curse_token:" + str(damage_per_turn)]
	var curse_inst := CardInstance.create_creature(state.allocate_id(), curse_def, target_is_player, null)
	var rt: Dictionary = _get_rt(curse_inst)
	rt["is_curse"] = true
	_sync_rt_to_instance(curse_inst, rt)
	hand.append(curse_inst)
	commands.append(VisualCommand.make(VisualCommand.Type.CURSE_ADDED, target_is_player, curse_inst.instance_id, -1, -1, damage_per_turn, curse_def.id))


func _shuffle_trap_into_deck(target_is_player: bool, trap_damage: int = 2) -> void:
	var deck: Array[CardDefinition] = state.player_deck if target_is_player else state.enemy_deck
	var trap_def := CardDefinition.new()
	trap_def.id = "SOUL_AGONY_TRAP"
	trap_def.name_key = "CARD_SOUL_AGONY"
	trap_def.desc_key = "CARD_SOUL_AGONY_DESC"
	trap_def.mana_cost = 0
	trap_def.attack = 0
	trap_def.health = 1
	trap_def.ability_ids = ["cast_when_drawn_token:" + str(trap_damage)]
	deck.append(trap_def)
	deck.shuffle()
	commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, not target_is_player, -1, -1, -1, trap_damage, "cast_when_drawn"))


## ============================================================================
## РОЗЫГРЫШ КАРТЫ ИЗ РУКИ (ВКЛЮЧАЯ ПРОКЛЯТИЯ, МАГНЕТИЗМ, ПОГЛОЩЕНИЕ И БОЕВЫЕ КЛИЧИ)
## ============================================================================

func play_creature(for_player: bool, hand_index: int, slot_index: int) -> bool:
	if state.game_over:
		return false
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var mana: int = state.player_mana if for_player else state.enemy_mana
	if hand_index < 0 or hand_index >= hand.size():
		return false

	var card: CardInstance = hand[hand_index]
	if card.current_mana_cost > mana:
		return false

	var rt: Dictionary = _get_rt(card)
	var played_cost: int = card.current_mana_cost

	## Сброс карты-проклятия из руки за ману (слот не требуется)
	if bool(rt.get("is_curse", false)) or _has_prop(card, "abyssal_curse_token"):
		if for_player:
			state.player_mana -= played_cost
		else:
			state.enemy_mana -= played_cost
		hand.remove_at(hand_index)
		_cards_played_this_turn[for_player] = int(_cards_played_this_turn.get(for_player, 0)) + 1
		commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana))
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, card.instance_id, -1, -1, 0, "curse_dispelled"))
		_on_card_played_hand_triggers(for_player, played_cost)
		return true

	if slot_index < 0 or slot_index >= board.size():
		return false

	var existing_unit: CardInstance = board[slot_index]
	var is_absorb_merge: bool = existing_unit != null and (_has_prop(card, "gluttony_absorb") or _has_prop(card, "magnetic"))
	if existing_unit != null and not is_absorb_merge:
		return false

	var prev_cards_played: int = int(_cards_played_this_turn.get(for_player, 0))
	if for_player:
		state.player_mana -= played_cost
	else:
		state.enemy_mana -= played_cost
	var remaining_mana: int = state.player_mana if for_player else state.enemy_mana
	hand.remove_at(hand_index)
	_cards_played_this_turn[for_player] = prev_cards_played + 1
	commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, remaining_mana))

	var active_unit: CardInstance = card
	if is_absorb_merge:
		_merge_into_existing_unit(existing_unit, card, for_player, slot_index)
		active_unit = existing_unit
	else:
		card.turns_on_board = 0
		if card.bound_spell == null and card.creature_def != null and card.creature_def.default_spell_id != "":
			card.bound_spell = _resolve_unit_spell(card.creature_def, for_player)
		card.spell_cooldown_left = 0
		var has_rush_atk: bool = _has_prop(card, "rush") or _has_prop(card, "rush_attack") or _has_prop(card, "charge")
		card.actions_left = card.get_max_actions_per_turn() if (has_rush_atk and not _is_unit_dormant(card)) else 0
		if _has_prop(card, "stealth"):
			rt["is_stealthed"] = true
			_sync_rt_to_instance(card, rt)
		board[slot_index] = card
		commands.append(VisualCommand.make(VisualCommand.Type.CREATURE_SUMMONED, for_player, card.instance_id, -1, slot_index, 0, card.creature_def.id if card.creature_def != null else ""))

	_trigger_on_summon_abilities(active_unit, card, for_player, slot_index, prev_cards_played, remaining_mana, is_absorb_merge)
	_on_card_played_hand_triggers(for_player, played_cost)
	run_death_reaper()
	return true


func _merge_into_existing_unit(host: CardInstance, incoming: CardInstance, for_player: bool, slot_index: int) -> void:
	host.current_attack += incoming.current_attack
	host.current_health += incoming.current_health
	host.max_health += incoming.max_health
	if incoming.has_divine_shield:
		host.has_divine_shield = true
	if _has_prop(incoming, "gluttony_absorb") and incoming.bound_spell != null:
		host.bound_spell = incoming.bound_spell.duplicate()
		host.spell_cooldown_left = 0
	for token in _collect_prop_tokens(incoming.creature_def):
		if token != "gluttony_absorb" and token != "magnetic":
			_grant_prop(host, token)
	var in_rt: Dictionary = _get_rt(incoming)
	for extra_token in in_rt.get("extra_props", []):
		_grant_prop(host, str(extra_token))
	commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, host.instance_id, incoming.instance_id, slot_index, incoming.current_attack, "gluttony_absorb"))


func _trigger_on_summon_abilities(unit: CardInstance, source_card: CardInstance, for_player: bool, slot_index: int, prev_cards_played: int, remaining_mana: int, was_merged: bool) -> void:
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board

	## 1. Перегрузка (Overload: X)
	if _has_prop(source_card, "overload"):
		var ov: int = maxi(1, _get_prop_value(source_card, "overload", 1))
		_locked_mana[for_player] = int(_locked_mana.get(for_player, 0)) + ov
		if "player_locked_mana" in state and for_player:
			state.set("player_locked_mana", int(_locked_mana[for_player]))
		if "enemy_locked_mana" in state and not for_player:
			state.set("enemy_locked_mana", int(_locked_mana[for_player]))
		commands.append(VisualCommand.make(VisualCommand.Type.MANA_LOCKED_CHANGED, for_player, unit.instance_id, -1, slot_index, ov, "overload"))

	## 2. Снятие всех заблокированных кристаллов маны (unlock_mana)
	if _has_prop(source_card, "unlock_mana"):
		var freed: int = int(_locked_mana.get(for_player, 0))
		_locked_mana[for_player] = 0
		if "player_locked_mana" in state and for_player:
			state.set("player_locked_mana", 0)
		if "enemy_locked_mana" in state and not for_player:
			state.set("enemy_locked_mana", 0)
		if freed > 0:
			if for_player:
				state.player_mana = mini(state.player_mana + freed, state.config.max_mana_cap)
			else:
				state.enemy_mana = mini(state.enemy_mana + freed, state.config.max_mana_cap)
			commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana))
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, freed, "unlock_mana"))

	## 3. Инвестиция 1 свободной маны ради +2 маны на следующем ходу (future_mana)
	if _has_prop(source_card, "future_mana"):
		var cur_m: int = state.player_mana if for_player else state.enemy_mana
		var invest: int = mini(1, cur_m)
		if invest > 0:
			if for_player:
				state.player_mana -= invest
			else:
				state.enemy_mana -= invest
			commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, state.player_mana if for_player else state.enemy_mana))
		_next_turn_bonus_mana[for_player] = int(_next_turn_bonus_mana.get(for_player, 0)) + 2
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, 2, "future_mana"))

	## 4. Жажда маны (Manathirst: X)
	if _has_prop(source_card, "manathirst"):
		var req_mana: int = maxi(1, _get_prop_value(source_card, "manathirst", 4))
		var max_m: int = state.player_max_mana if for_player else state.enemy_max_mana
		if max_m >= req_mana:
			unit.current_attack += 2
			unit.current_health += 2
			unit.max_health += 2
			unit.has_divine_shield = true
			draw_card(for_player)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, req_mana, "manathirst"))

	## 5. Серия приёмов (Combo)
	if _has_prop(source_card, "combo") and prev_cards_played > 0:
		unit.current_attack += 2
		unit.current_health += 1
		unit.max_health += 1
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, 2, "combo"))

	## 6. Финал (Finale — оставшаяся мана == 0)
	if _has_prop(source_card, "finale") and remaining_mana == 0:
		unit.current_attack += 2
		unit.current_health += 2
		unit.max_health += 2
		draw_card(for_player)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, 2, "finale"))

	## 7. Позиционная аура на соседей при выходе (adjacent_buff)
	if _has_prop(source_card, "adjacent_buff"):
		for adj_idx in [slot_index - 1, slot_index + 1]:
			if adj_idx >= 0 and adj_idx < board.size() and board[adj_idx] != null:
				var neighbor: CardInstance = board[adj_idx]
				neighbor.current_attack += 1
				neighbor.current_health += 1
				neighbor.max_health += 1
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, 1, "adjacent_buff"))

	## 8. Пожирание слабого союзника при призыве (devour_weaker)
	if _has_prop(source_card, "devour_weaker") and not was_merged:
		var weakest_idx: int = -1
		var weakest_atk: int = 999999
		for i in range(board.size()):
			var ally: CardInstance = board[i]
			if ally != null and ally != unit and not _is_unit_dormant(ally):
				if ally.current_attack < unit.current_attack and ally.current_attack < weakest_atk:
					weakest_atk = ally.current_attack
					weakest_idx = i
		if weakest_idx != -1:
			var victim: CardInstance = board[weakest_idx]
			unit.current_attack += maxi(1, victim.current_attack)
			unit.current_health += maxi(1, victim.current_health)
			unit.max_health += maxi(1, victim.current_health)
			victim.current_health = 0
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, victim.instance_id, weakest_idx, victim.current_attack, "devour_weaker"))

	## 9. Размен здоровьем с вражеским существом при выходе (stat_swap)
	if _has_prop(source_card, "stat_swap"):
		var best_enemy: CardInstance = null
		for opp_u in opp_board:
			if opp_u != null and not _is_unit_dormant(opp_u) and not _is_unit_stealthed(opp_u):
				if best_enemy == null or opp_u.current_health > best_enemy.current_health:
					best_enemy = opp_u
		if best_enemy != null and best_enemy.current_health != unit.current_health:
			var my_hp: int = maxi(1, unit.current_health)
			var opp_hp: int = maxi(1, best_enemy.current_health)
			unit.current_health = opp_hp
			unit.max_health = maxi(unit.max_health, opp_hp)
			best_enemy.current_health = my_hp
			best_enemy.max_health = maxi(best_enemy.max_health, my_hp)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, best_enemy.instance_id, slot_index, opp_hp, "stat_swap"))

	## 10. Зеркальное отражение (mirror_copy): призыв упрощённой 2/2 копии врага
	if _has_prop(source_card, "mirror_copy"):
		var free_slot: int = -1
		for i in range(board.size()):
			if board[i] == null:
				free_slot = i
				break
		var target_enemy: CardInstance = null
		for opp_u in opp_board:
			if opp_u != null and not _is_unit_dormant(opp_u) and not _is_unit_stealthed(opp_u):
				if target_enemy == null or opp_u.current_attack > target_enemy.current_attack:
					target_enemy = opp_u
		if free_slot != -1 and target_enemy != null and target_enemy.creature_def != null:
			var copy_spell: SpellDefinition = target_enemy.bound_spell.duplicate() if target_enemy.bound_spell != null else null
			var mirror := CardInstance.create_creature(state.allocate_id(), target_enemy.creature_def, for_player, copy_spell)
			mirror.current_attack = 2
			mirror.current_health = 2
			mirror.max_health = 2
			mirror.turns_on_board = 0
			mirror.actions_left = 1 if (_has_prop(mirror, "rush") or _has_prop(mirror, "rush_attack") or _has_prop(mirror, "charge")) else 0
			board[free_slot] = mirror
			commands.append(VisualCommand.make(VisualCommand.Type.CREATURE_SUMMONED, for_player, mirror.instance_id, target_enemy.instance_id, free_slot, 2, "mirror_copy"))

	## 11. Проклятие в руку (abyssal_curse) и Ловушка в колоду (cast_when_drawn)
	if _has_prop(source_card, "abyssal_curse"):
		var curse_dmg: int = maxi(1, _get_prop_value(source_card, "abyssal_curse", 2))
		_give_curse_card_to_hand(not for_player, curse_dmg)
	if _has_prop(source_card, "cast_when_drawn"):
		var trap_dmg: int = maxi(1, _get_prop_value(source_card, "cast_when_drawn", 2))
		_shuffle_trap_into_deck(not for_player, trap_dmg)


func _on_card_played_hand_triggers(for_player: bool, played_cost: int) -> void:
	## Порча (Corrupt): карты в руке дешевле сыгранной карты усиливаются
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	for card in hand:
		if card == null:
			continue
		var rt: Dictionary = _get_rt(card)
		if _has_prop(card, "corrupt") and not bool(rt.get("is_corrupted", false)):
			if played_cost > card.current_mana_cost:
				rt["is_corrupted"] = true
				card.current_attack += 2
				card.current_health += 2
				card.max_health += 2
				if card.bound_spell != null:
					card.bound_spell.spell_level += 1
				_sync_rt_to_instance(card, rt)
				commands.append(VisualCommand.make(VisualCommand.Type.CARD_CORRUPTED, for_player, card.instance_id, -1, -1, 2, "corrupt"))


## ============================================================================
## ПРИМЕНЕНИЕ ЗАКЛИНАНИЯ СУЩЕСТВА СО СТОЛА
## ============================================================================

func cast_unit_spell(for_player: bool, caster_slot: int, target_id: int = -1) -> bool:
	if state.game_over:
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
	var remaining_mana: int = state.player_mana if for_player else state.enemy_mana
	commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, for_player, -1, -1, -1, remaining_mana))

	_break_stealth(caster, for_player)

	caster.spell_cooldown_left = maxi(1, sp.cooldown_turns)
	commands.append(VisualCommand.make(VisualCommand.Type.SPELL_CAST, for_player, caster.instance_id, target_id, caster_slot, power, sp.id))

	var spell_poisonous: bool = _has_prop(caster, "poisonous") or _has_prop(caster, "spell_poisonous")
	var spell_lifesteal: bool = caster.has_spell_lifesteal() or _has_prop(caster, "spell_lifesteal")

	match sp.effect_type:
		SpellDefinition.EffectType.DAMAGE:
			if sp.target_type == SpellDefinition.TargetType.ALL_ENEMIES:
				var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
				var total_dealt: int = 0
				for opp_u in opp_board:
					if opp_u != null and not _is_unit_dormant(opp_u):
						total_dealt += _deal_damage_to_unit(caster, opp_u, power, for_player, true, spell_poisonous)
				if total_dealt > 0 and spell_lifesteal:
					_heal_hero(for_player, total_dealt)
			else:
				var dealt: int = _apply_damage_to_target(caster, for_player, target_id, power, spell_poisonous)
				if dealt > 0 and spell_lifesteal:
					_heal_hero(for_player, dealt)
		SpellDefinition.EffectType.HEAL_LIFESTEAL:
			var dealt_ls: int = _apply_damage_to_target(caster, for_player, target_id, power, spell_poisonous)
			if dealt_ls > 0:
				_heal_hero(for_player, dealt_ls)
		SpellDefinition.EffectType.DRAW_CARDS:
			for i in range(maxi(1, power)):
				draw_card(for_player)
		SpellDefinition.EffectType.STUN_CONTROL:
			var unit: CardInstance = state.find_unit_by_id(target_id)
			if unit != null and not _is_unit_dormant(unit):
				unit.stun_turns_left = maxi(1, power)
		SpellDefinition.EffectType.BUFF_STATS:
			var ally: CardInstance = state.find_unit_by_id(target_id)
			if ally != null and not _is_unit_dormant(ally):
				ally.current_attack += power
				ally.current_health += power
				ally.max_health += power

	if sp.id == "homeless_invest" or _has_prop(caster, "future_mana"):
		_next_turn_bonus_mana[for_player] = int(_next_turn_bonus_mana.get(for_player, 0)) + maxi(1, power)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, caster.instance_id, -1, caster_slot, power, "future_mana"))
	elif sp.id == "mirror_spell":
		_trigger_on_summon_abilities(caster, caster, for_player, caster_slot, 0, remaining_mana, false)

	_advance_env_progress_for_side(for_player, ZoneEffect.ConditionType.SPELLS_CAST, 1)
	run_death_reaper()
	return true


## ============================================================================
## АТАКА СУЩЕСТВА
## ============================================================================

func attack(for_player: bool, attacker_slot: int, target_slot: int) -> bool:
	if state.game_over:
		return false
	var my_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	if attacker_slot < 0 or attacker_slot >= my_board.size():
		return false
	var attacker: CardInstance = my_board[attacker_slot]
	if attacker == null or attacker.actions_left <= 0 or attacker.is_stunned or _is_unit_dormant(attacker) or attacker.current_attack <= 0:
		return false

	var has_taunt: bool = false
	for u in opp_board:
		if u != null and u.has_taunt() and not _is_unit_dormant(u) and not _is_unit_stealthed(u):
			has_taunt = true
			break

	if target_slot < 0:
		if has_taunt:
			return false
		## Натиск (rush) на 0-м ходу атакует только существ, Рывок (charge) — и героя
		if attacker.turns_on_board == 0 and _has_prop(attacker, "rush") and not _has_prop(attacker, "charge") and not _has_prop(attacker, "rush_attack"):
			return false
		attacker.actions_left -= 1
		_break_stealth(attacker, for_player)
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

	attacker.actions_left -= 1
	_break_stealth(attacker, for_player)
	var dmg_to_defender: int = attacker.current_attack
	var dmg_to_attacker: int = defender.current_attack
	commands.append(VisualCommand.make(VisualCommand.Type.ATTACK_EXECUTED, for_player, attacker.instance_id, defender.instance_id, target_slot, dmg_to_defender))

	var atk_poison: bool = _has_prop(attacker, "poisonous")
	var def_poison: bool = _has_prop(defender, "poisonous")

	var actual_to_def: int = _deal_damage_to_unit(attacker, defender, dmg_to_defender, for_player, true, atk_poison)
	if actual_to_def > 0 and attacker.has_lifesteal():
		_heal_hero(for_player, actual_to_def)

	## Сплэш-урон по соседним врагам (cleave)
	if _has_prop(attacker, "cleave") and dmg_to_defender > 0:
		for adj_slot in [target_slot - 1, target_slot + 1]:
			if adj_slot >= 0 and adj_slot < opp_board.size():
				var adj_enemy: CardInstance = opp_board[adj_slot]
				if adj_enemy != null and not _is_unit_dormant(adj_enemy):
					var cleave_dealt: int = _deal_damage_to_unit(attacker, adj_enemy, dmg_to_defender, for_player, true, atk_poison)
					if cleave_dealt > 0 and attacker.has_lifesteal():
						_heal_hero(for_player, cleave_dealt)

	if dmg_to_attacker > 0:
		var actual_to_atk: int = _deal_damage_to_unit(defender, attacker, dmg_to_attacker, not for_player, false, def_poison)
		if actual_to_atk > 0 and defender.has_lifesteal():
			_heal_hero(not for_player, actual_to_atk)

	run_death_reaper()
	return true


## ============================================================================
## ОБРАБОТКА УРОНА, ЛЕЧЕНИЯ И ТРИГГЕРОВ ПОПАДАНИЯ
## ============================================================================

func _deal_damage_to_unit(source: CardInstance, target: CardInstance, amount: int, source_is_player: bool, is_active_turn_action: bool, is_poisonous: bool = false) -> int:
	if target == null or amount <= 0 or _is_unit_dormant(target):
		return 0
	var target_is_player: bool = target.owner_is_player
	var actual: int = target.take_damage(amount)
	if actual == 0:
		commands.append(VisualCommand.make(VisualCommand.Type.SHIELD_BROKEN, target_is_player, source.instance_id if source != null else -1, target.instance_id))
		return 0

	commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, source_is_player, source.instance_id if source != null else -1, target.instance_id, -1, actual))
	if target_is_player != source_is_player:
		_on_damage_to_enemy_units(source_is_player, actual)

	if is_poisonous and target.current_health > 0:
		target.current_health = 0
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, source_is_player, source.instance_id if source != null else -1, target.instance_id, -1, 0, "poisonous"))

	if is_active_turn_action and source != null:
		if target.current_health == 0 and _has_prop(source, "honorable_kill"):
			source.spell_cooldown_left = 0
			if source_is_player:
				state.player_mana = mini(state.player_mana + 1, state.config.max_mana_cap)
			else:
				state.enemy_mana = mini(state.enemy_mana + 1, state.config.max_mana_cap)
			commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, source_is_player, -1, -1, -1, state.player_mana if source_is_player else state.enemy_mana))
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, source_is_player, source.instance_id, target.instance_id, -1, 1, "honorable_kill"))
		elif target.current_health < 0 and _has_prop(source, "overkill"):
			var excess: int = absi(target.current_health)
			_damage_hero(not source_is_player, excess)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, source_is_player, source.instance_id, -1, -1, excess, "overkill"))

	if target.current_health > 0:
		var t_rt: Dictionary = _get_rt(target)
		if _has_prop(target, "frenzy") and not bool(t_rt.get("frenzy_used", false)):
			t_rt["frenzy_used"] = true
			target.current_attack += 3
			target.current_health += 2
			target.max_health += 2
			target.spell_cooldown_left = 0
			_sync_rt_to_instance(target, t_rt)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, target_is_player, target.instance_id, -1, -1, 3, "frenzy"))

		if _has_prop(target, "damage_grow") or _has_prop(target, "enrage_aura"):
			var grow: int = maxi(1, _get_prop_value(target, "damage_grow", 2))
			target.current_attack += grow
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, target_is_player, target.instance_id, -1, -1, grow, "damage_grow"))

		if _has_prop(target, "lucifer_absorb") and source != null:
			var absorbed_any: bool = false
			for token in _collect_prop_tokens(source.creature_def):
				var base_t: String = token.split(":")[0]
				if base_t != "lucifer_absorb" and base_t != "dormant" and _grant_prop(target, token):
					absorbed_any = true
			var src_rt: Dictionary = _get_rt(source)
			for extra_t in src_rt.get("extra_props", []):
				var str_t: String = str(extra_t)
				if not str_t.begins_with("lucifer_absorb") and _grant_prop(target, str_t):
					absorbed_any = true
			if absorbed_any:
				target.current_attack += 1
				target.current_health += 1
				target.max_health += 1
				commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, target_is_player, target.instance_id, source.instance_id, -1, 1, "lucifer_absorb"))

	return actual


func _heal_unit(target: CardInstance, amount: int, for_player: bool) -> void:
	if target == null or amount <= 0 or _is_unit_dormant(target):
		return
	var missing: int = maxi(0, target.max_health - target.current_health)
	var actual_heal: int = mini(amount, missing)
	var overheal_amount: int = maxi(0, amount - missing)
	target.current_health += actual_heal
	if actual_heal > 0:
		commands.append(VisualCommand.make(VisualCommand.Type.HEAL_APPLIED, for_player, -1, target.instance_id, -1, actual_heal))
	if overheal_amount > 0 and _has_prop(target, "overheal"):
		target.max_health += overheal_amount
		target.current_health += overheal_amount
		target.current_attack += 1
		if target.spell_cooldown_left > 0:
			target.spell_cooldown_left -= 1
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, target.instance_id, -1, -1, overheal_amount, "overheal"))


func _on_dormant_awaken(unit: CardInstance, for_player: bool, slot_idx: int) -> void:
	unit.current_attack += 2
	unit.current_health += 2
	unit.max_health += 2
	unit.actions_left = unit.get_max_actions_per_turn()
	commands.append(VisualCommand.make(VisualCommand.Type.UNIT_REBORN, for_player, unit.instance_id, -1, slot_idx, 2, "dormant_awaken"))
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	for opp_u in opp_board:
		if opp_u != null and not _is_unit_dormant(opp_u):
			_deal_damage_to_unit(unit, opp_u, 2, for_player, true, false)


func _trigger_fire_mage_blast(unit: CardInstance, for_player: bool, slot_idx: int) -> void:
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	var best_target: CardInstance = null
	for opp_u in opp_board:
		if opp_u != null and not _is_unit_dormant(opp_u):
			if best_target == null or opp_u.current_health > best_target.current_health:
				best_target = opp_u
	var blast_dmg: int = maxi(6, _get_prop_value(unit, "fire_mage_charge", 8))
	if best_target != null:
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, best_target.instance_id, slot_idx, blast_dmg, "fire_mage_charge"))
		_deal_damage_to_unit(unit, best_target, blast_dmg, for_player, true, false)
	else:
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_idx, blast_dmg, "fire_mage_charge"))
		_damage_hero(not for_player, blast_dmg)
	run_death_reaper()


## ============================================================================
## ОКРУЖЕНИЕ (АЛТАРЬ)
## ============================================================================

func activate_prepared_environment(for_player: bool) -> bool:
	if state.game_over:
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


func _on_damage_to_enemy_units(attacker_is_player: bool, amount: int) -> void:
	if amount <= 0:
		return
	_advance_env_progress_for_side(attacker_is_player, ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS, amount)


func _on_unit_killed(killer_is_player: bool) -> void:
	_advance_env_progress_for_side(killer_is_player, ZoneEffect.ConditionType.ENEMY_KILLS, 1)


func _advance_env_progress_for_side(for_player: bool, cond_type: ZoneEffect.ConditionType, amount: int) -> void:
	if amount <= 0 or not _can_side_accumulate_env(for_player):
		return
	var prep: ZoneEffect = state.player_prepared_env if for_player else state.enemy_prepared_env
	if prep != null and prep.condition_type == cond_type and not prep.is_ready_to_activate():
		prep.register_progress(amount)
		commands.append(VisualCommand.make(VisualCommand.Type.ENV_PROGRESS, for_player, -1, -1, -1, prep.current_progress))


func _can_side_accumulate_env(for_player: bool) -> bool:
	var prep: ZoneEffect = state.player_prepared_env if for_player else state.enemy_prepared_env
	if prep == null:
		return false
	if prep.replace_mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY:
		var own_half: ZoneEffect = state.player_half_env if for_player else state.enemy_half_env
		return own_half == null
	return state.can_accumulate_env_progress()


## ============================================================================
## СМЕРТЬ СУЩЕСТВ, ПЕРЕРОЖДЕНИЕ, ПРЕДСМЕРТНЫЕ ХРИПЫ И НАСЫЩЕНИЕ (INFUSE)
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

					if _has_prop(u, "phoenix_rebirth"):
						var rt: Dictionary = _get_rt(u)
						var stage: int = int(rt.get("rebirth_stage", 0))
						if stage < 2:
							stage += 1
							rt["rebirth_stage"] = stage
							if stage == 1:
								u.current_attack = 5
								u.current_health = 5
								u.max_health = 5
							else:
								u.current_attack = 9
								u.current_health = 3
								u.max_health = 3
							u.actions_left = 0
							_sync_rt_to_instance(u, rt)
							commands.append(VisualCommand.make(VisualCommand.Type.UNIT_REBORN, side, u.instance_id, -1, i, stage, "phoenix_rebirth"))
							continue

					var u_rt: Dictionary = _get_rt(u)
					if (u.has_reborn or _has_prop(u, "reborn")) and not bool(u_rt.get("reborn_used", false)):
						u_rt["reborn_used"] = true
						u.has_reborn = false
						u.has_divine_shield = false
						u.current_health = 1
						u.actions_left = 0
						_sync_rt_to_instance(u, u_rt)
						commands.append(VisualCommand.make(VisualCommand.Type.UNIT_REBORN, side, u.instance_id, -1, i, 1, "reborn"))
						continue

					discard.append(u.creature_def)
					board[i] = null
					_unit_runtime.erase(u.instance_id)
					commands.append(VisualCommand.make(VisualCommand.Type.UNIT_DIED, side, u.instance_id, -1, i))
					_on_unit_killed(not side)
					_on_friendly_unit_died(side, u)
					_trigger_deathrattle(u, side, i)

	if state.player_hp <= 0 or state.enemy_hp <= 0:
		state.game_over = true
		state.player_won = state.enemy_hp <= 0 and state.player_hp > 0
		commands.append(VisualCommand.make(VisualCommand.Type.GAME_OVER, state.player_won))


func _on_friendly_unit_died(owner_is_player: bool, dead_unit: CardInstance) -> void:
	_friendly_deaths_total[owner_is_player] = int(_friendly_deaths_total.get(owner_is_player, 0)) + 1
	var hand: Array[CardInstance] = state.player_hand if owner_is_player else state.enemy_hand
	for card in hand:
		if card == null:
			continue
		if _has_prop(card, "infuse"):
			var req: int = maxi(1, _get_prop_value(card, "infuse", 2))
			var rt: Dictionary = _get_rt(card)
			var prog: int = int(rt.get("infuse_progress", 0))
			if prog < req:
				prog += 1
				rt["infuse_progress"] = prog
				if prog >= req:
					card.current_attack += 3
					card.current_health += 3
					card.max_health += 3
					if card.bound_spell != null:
						card.bound_spell.spell_level += 1
					commands.append(VisualCommand.make(VisualCommand.Type.CARD_INFUSED, owner_is_player, card.instance_id, dead_unit.instance_id, -1, 3, "infuse"))
				_sync_rt_to_instance(card, rt)


func _trigger_deathrattle(unit: CardInstance, owner_is_player: bool, slot_idx: int) -> void:
	if unit == null:
		return
	var board: Array[CardInstance] = state.player_board if owner_is_player else state.enemy_board

	if _has_prop(unit, "deathrattle_draw"):
		commands.append(VisualCommand.make(VisualCommand.Type.DEATHRATTLE_TRIGGERED, owner_is_player, unit.instance_id, -1, slot_idx, 1, "deathrattle_draw"))
		draw_card(owner_is_player)

	if _has_prop(unit, "sacrifice_buff"):
		var bonus_atk: int = maxi(2, unit.current_attack)
		var bonus_hp: int = maxi(2, unit.max_health)
		for ally in board:
			if ally != null and ally.current_health > 0 and not _is_unit_dormant(ally):
				ally.current_attack += bonus_atk
				ally.current_health += bonus_hp
				ally.max_health += bonus_hp
				commands.append(VisualCommand.make(VisualCommand.Type.DEATHRATTLE_TRIGGERED, owner_is_player, unit.instance_id, ally.instance_id, slot_idx, bonus_atk, "sacrifice_buff"))
				break

	if _has_prop(unit, "death_buff_board"):
		var buff_val: int = maxi(1, _get_prop_value(unit, "death_buff_board", 1))
		var buffed_any: bool = false
		for ally in board:
			if ally != null and ally.current_health > 0 and not _is_unit_dormant(ally):
				ally.current_attack += buff_val
				ally.current_health += buff_val
				ally.max_health += buff_val
				buffed_any = true
		if buffed_any:
			commands.append(VisualCommand.make(VisualCommand.Type.DEATHRATTLE_TRIGGERED, owner_is_player, unit.instance_id, -1, slot_idx, buff_val, "death_buff_board"))


## ============================================================================
## ВСПОМОГАТЕЛЬНЫЕ МЕТОДЫ УРОНА И ВАЛИДАЦИИ ЦЕЛЕЙ
## ============================================================================

func _apply_damage_to_target(caster: CardInstance, for_player: bool, target_id: int, amount: int, is_poisonous: bool = false) -> int:
	if target_id < 0:
		_damage_hero(not for_player, amount)
		return amount
	var unit: CardInstance = state.find_unit_by_id(target_id)
	if unit != null and not _is_unit_dormant(unit):
		return _deal_damage_to_unit(caster, unit, amount, for_player, true, is_poisonous)
	return 0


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
			if _has_prop(enemy_unit, "elusive"):
				return false
			return not _is_unit_dormant(enemy_unit) and not _is_unit_stealthed(enemy_unit)
		SpellDefinition.TargetType.ALLY_UNIT:
			if target_id < 0:
				return false
			var ally_unit: CardInstance = state.find_unit_by_id(target_id)
			if ally_unit == null or ally_unit.owner_is_player != for_player or _is_unit_dormant(ally_unit):
				return false
			return not _has_prop(ally_unit, "elusive")
		SpellDefinition.TargetType.ANY_UNIT:
			if target_id < 0:
				return false
			var any_unit: CardInstance = state.find_unit_by_id(target_id)
			if any_unit == null or _is_unit_dormant(any_unit) or _has_prop(any_unit, "elusive"):
				return false
			if any_unit.owner_is_player != for_player and _is_unit_stealthed(any_unit):
				return false
			return true
	return false
