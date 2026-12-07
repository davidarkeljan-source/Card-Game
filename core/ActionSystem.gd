class_name ActionSystem
extends RefCounted

var state: BattleState
var spell_db: Dictionary = {}
var rng: RandomNumberGenerator
var commands: Array[VisualCommand] = []


func _init(p_state: BattleState, p_spells: Dictionary = {}, p_rng: RandomNumberGenerator = null) -> void:
	state = p_state
	spell_db = p_spells
	rng = p_rng if p_rng != null else RandomNumberGenerator.new()


func pop_commands() -> Array[VisualCommand]:
	var out: Array[VisualCommand] = commands.duplicate()
	commands.clear()
	return out


func _emit(type: VisualCommand.Type, is_player: bool = true, slot_index: int = -1, source_id: int = -1, target_id: int = -1, value: int = 0, tag: String = "") -> void:
	var cmd := VisualCommand.new()
	cmd.type = type
	cmd.is_player = is_player
	cmd.slot_index = slot_index
	cmd.source_id = source_id
	cmd.target_id = target_id
	cmd.value = value
	cmd.tag = tag
	commands.append(cmd)


func _resolve_unit_spell(def: CardDefinition, for_player: bool) -> SpellDefinition:
	if def == null:
		return null
	var spell_id: String = def.default_spell_id
	var level: int = 1
	if for_player and SaveManager != null and SaveManager.owned_creatures.has(def.id):
		var entry: Dictionary = SaveManager.owned_creatures[def.id]
		var equipped_id: String = str(entry.get("equipped_spell_id", spell_id))
		if equipped_id != "":
			spell_id = equipped_id
		level = maxi(1, int(entry.get("spell_level", 1)))
	if spell_id == "":
		return null

	var base_spell: SpellDefinition = spell_db.get(spell_id, null)
	if base_spell == null:
		base_spell = GameData.get_spell(spell_id)
	if base_spell == null:
		return null

	var inst_spell: SpellDefinition = base_spell.duplicate()
	inst_spell.spell_level = level
	return inst_spell


func start_turn(for_player: bool) -> void:
	if state.game_over:
		return
	state.is_player_turn = for_player
	if for_player:
		state.turn_number += 1
		state.player_max_mana = mini(state.player_max_mana + 1, state.config.max_mana_cap) if state.turn_number > 1 else state.config.start_mana
		state.player_mana = state.player_max_mana
	else:
		state.enemy_max_mana = mini(state.enemy_max_mana + 1, state.config.max_mana_cap) if state.turn_number > 1 else state.config.start_mana
		state.enemy_mana = state.enemy_max_mana

	_emit(VisualCommand.Type.TURN_STARTED, for_player, -1, -1, -1, state.turn_number, "")

	var active_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	for u in active_board:
		if u != null:
			u.turns_on_board += 1
			if u.spell_cooldown_left > 0:
				u.spell_cooldown_left -= 1
			u.actions_left = 0 if u.is_stunned else 1

	_advance_env_progress_for_side(for_player, ZoneEffect.ConditionType.TURNS_PASSED, 1)
	_process_environment_turn(for_player)
	if not state.game_over:
		draw_card(for_player)


func end_turn(for_player: bool) -> void:
	if state.game_over:
		return
	var ended_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	for u in ended_board:
		if u != null and u.stun_turns_left > 0:
			u.stun_turns_left = maxi(0, u.stun_turns_left - 1)


func draw_card(for_player: bool) -> bool:
	if state.game_over:
		return false
	var deck: Array[CardDefinition] = state.player_deck if for_player else state.enemy_deck
	var discard: Array[CardDefinition] = state.player_discard if for_player else state.enemy_discard
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand

	if deck.is_empty():
		if discard.is_empty():
			return false
		deck.append_array(discard)
		discard.clear()
		_shuffle_array(deck)
		_emit(VisualCommand.Type.DECK_RESHUFFLED, for_player)

	var def: CardDefinition = deck.pop_back()
	var inst_id: int = state.allocate_instance_id()
	var bound_sp: SpellDefinition = _resolve_unit_spell(def, for_player)
	var inst: CardInstance = CardInstance.create_creature(inst_id, def, for_player, bound_sp)

	if hand.size() >= state.config.hand_limit:
		discard.append(def)
		_emit(VisualCommand.Type.CARD_BURNED, for_player, -1, inst_id, -1, 0, def.id)
		return false

	hand.append(inst)
	_emit(VisualCommand.Type.CARD_DRAWN, for_player, -1, inst_id, -1, 0, def.id)
	return true


func play_creature(for_player: bool, hand_index: int, slot_index: int) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	if hand_index < 0 or hand_index >= hand.size():
		return false
	if slot_index < 0 or slot_index >= board.size() or board[slot_index] != null:
		return false

	var card: CardInstance = hand[hand_index]
	var mana: int = state.player_mana if for_player else state.enemy_mana
	if card.current_mana_cost > mana:
		return false

	if for_player:
		state.player_mana -= card.current_mana_cost
	else:
		state.enemy_mana -= card.current_mana_cost

	hand.remove_at(hand_index)
	card.owner_is_player = for_player
	card.turns_on_board = 0
	card.stun_turns_left = 0
	card.spell_cooldown_left = 0
	if card.creature_def != null:
		card.bound_spell = _resolve_unit_spell(card.creature_def, for_player)
	card.actions_left = 1 if (card.creature_def != null and card.creature_def.tags.has("charge")) else 0
	board[slot_index] = card

	_emit(VisualCommand.Type.CREATURE_SUMMONED, for_player, slot_index, card.instance_id, -1, card.current_mana_cost, card.get_definition_id())
	return true


func cast_unit_spell(for_player: bool, caster_slot: int, target_id: int = -1) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	if caster_slot < 0 or caster_slot >= board.size() or board[caster_slot] == null:
		return false

	var caster: CardInstance = board[caster_slot]
	var mana: int = state.player_mana if for_player else state.enemy_mana
	if not caster.can_cast_bound_spell(mana):
		return false

	var sp: SpellDefinition = caster.bound_spell
	if not _is_valid_spell_target(for_player, sp, target_id):
		return false

	if for_player:
		state.player_mana -= sp.mana_cost
	else:
		state.enemy_mana -= sp.mana_cost

	caster.spell_cooldown_left = maxi(1, sp.cooldown_turns)
	var power: int = caster.get_bound_spell_power()
	_emit(VisualCommand.Type.SPELL_CAST, for_player, caster_slot, caster.instance_id, target_id, power, sp.id)

	match sp.effect_type:
		SpellDefinition.EffectType.DAMAGE:
			if sp.target_type == SpellDefinition.TargetType.ALL_ENEMIES:
				var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
				for i in range(opp_board.size()):
					if opp_board[i] != null:
						_damage_unit(not for_player, i, power)
				_cleanup_dead_units()
			elif target_id < 0:
				_damage_hero(not for_player, power)
			else:
				var slot_info: Dictionary = _find_board_slot_by_unit_id(target_id)
				if not slot_info.is_empty():
					_damage_unit(slot_info["is_player"], slot_info["slot"], power)
					_cleanup_dead_units()

		SpellDefinition.EffectType.HEAL_LIFESTEAL:
			var dealt: int = 0
			if target_id < 0:
				dealt = _damage_hero(not for_player, power)
			else:
				var slot_info: Dictionary = _find_board_slot_by_unit_id(target_id)
				if not slot_info.is_empty():
					dealt = _damage_unit(slot_info["is_player"], slot_info["slot"], power)
					_cleanup_dead_units()
			if dealt > 0:
				_heal_hero(for_player, dealt)

		SpellDefinition.EffectType.DRAW_CARDS:
			for i in range(maxi(1, power)):
				if state.game_over:
					break
				draw_card(for_player)

		SpellDefinition.EffectType.STUN_CONTROL:
			var target_unit: CardInstance = state.find_unit_by_id(target_id)
			if target_unit != null:
				target_unit.stun_turns_left = maxi(1, power)
				target_unit.actions_left = 0

		SpellDefinition.EffectType.BUFF_STATS:
			var target_unit: CardInstance = state.find_unit_by_id(target_id)
			if target_unit != null:
				target_unit.current_attack += power
				target_unit.current_health += power
				target_unit.max_health += power

	_advance_env_progress_for_side(for_player, ZoneEffect.ConditionType.SPELLS_CAST, 1)
	_check_game_over()
	return true


func attack(for_player: bool, attacker_slot: int, target_slot: int) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
	var atk_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var def_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	if attacker_slot < 0 or attacker_slot >= atk_board.size() or atk_board[attacker_slot] == null:
		return false

	var attacker: CardInstance = atk_board[attacker_slot]
	if attacker.is_stunned or attacker.actions_left <= 0 or attacker.current_attack <= 0:
		return false

	var has_taunt_defender: bool = false
	for u in def_board:
		if u != null and u.has_taunt():
			has_taunt_defender = true
			break

	if target_slot < 0:
		if has_taunt_defender:
			return false
	else:
		if target_slot >= def_board.size() or def_board[target_slot] == null:
			return false
		if has_taunt_defender and not def_board[target_slot].has_taunt():
			return false

	attacker.actions_left -= 1
	var atk_dmg: int = attacker.current_attack
	_emit(VisualCommand.Type.ATTACK_EXECUTED, for_player, attacker_slot, attacker.instance_id, target_slot, atk_dmg, "")

	if target_slot < 0:
		var hero_dealt: int = _damage_hero(not for_player, atk_dmg)
		if attacker.has_lifesteal() and hero_dealt > 0:
			_heal_hero(for_player, hero_dealt)
	else:
		var defender: CardInstance = def_board[target_slot]
		var def_dmg: int = defender.current_attack
		var unit_dealt: int = _damage_unit(not for_player, target_slot, atk_dmg)
		if attacker.has_lifesteal() and unit_dealt > 0:
			_heal_hero(for_player, unit_dealt)
		if def_dmg > 0 and defender.current_health > 0:
			var ret_dealt: int = _damage_unit(for_player, attacker_slot, def_dmg)
			if defender.has_lifesteal() and ret_dealt > 0:
				_heal_hero(not for_player, ret_dealt)
		_cleanup_dead_units()

	_check_game_over()
	return true


func activate_prepared_environment(for_player: bool) -> bool:
	if state.game_over:
		return false
	var prep: ZoneEffect = state.player_prepared_env if for_player else state.enemy_prepared_env
	if prep == null or not prep.is_ready_to_activate():
		return false

	prep.current_progress = 0
	var active_env: ZoneEffect = prep.clone_runtime()
	active_env.owner_is_player = for_player
	active_env.remaining_turns = maxi(1, active_env.duration_turns)

	if active_env.replace_mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY:
		if for_player:
			state.player_half_env = active_env
		else:
			state.enemy_half_env = active_env
	else:
		state.player_half_env = active_env.clone_runtime()
		state.enemy_half_env = active_env.clone_runtime()

	_emit(VisualCommand.Type.ENV_ACTIVATED, for_player, -1, -1, -1, active_env.remaining_turns, active_env.id)
	return true


func _is_valid_spell_target(for_player: bool, sp: SpellDefinition, target_id: int) -> bool:
	if sp == null:
		return false
	match sp.target_type:
		SpellDefinition.TargetType.NONE, SpellDefinition.TargetType.ALL_ENEMIES:
			return true
		SpellDefinition.TargetType.ENEMY_HERO:
			return target_id < 0
		SpellDefinition.TargetType.ALLY_UNIT:
			var ally_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
			for u in ally_board:
				if u != null and u.instance_id == target_id:
					return true
			return false
		SpellDefinition.TargetType.ANY_UNIT:
			if state.find_unit_by_id(target_id) == null:
				return false
			return not _find_board_slot_by_unit_id(target_id).is_empty()
		_:
			if target_id < 0:
				return true
			var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
			for u in opp_board:
				if u != null and u.instance_id == target_id:
					return true
			return false


func _find_board_slot_by_unit_id(unit_id: int) -> Dictionary:
	for i in range(state.player_board.size()):
		if state.player_board[i] != null and state.player_board[i].instance_id == unit_id:
			return {"is_player": true, "slot": i, "unit": state.player_board[i]}
	for i in range(state.enemy_board.size()):
		if state.enemy_board[i] != null and state.enemy_board[i].instance_id == unit_id:
			return {"is_player": false, "slot": i, "unit": state.enemy_board[i]}
	return {}


func _damage_hero(target_is_player: bool, amount: int) -> int:
	if amount <= 0:
		return 0
	if target_is_player:
		state.player_hp -= amount
	else:
		state.enemy_hp -= amount
	_emit(VisualCommand.Type.DAMAGE_DEALT, not target_is_player, -1, -1, -1, amount, "")
	return amount


func _heal_hero(target_is_player: bool, amount: int) -> int:
	if amount <= 0:
		return 0
	var actual: int = 0
	if target_is_player:
		var before: int = state.player_hp
		state.player_hp = mini(state.player_hp + amount, state.player_max_hp)
		actual = state.player_hp - before
	else:
		var before: int = state.enemy_hp
		state.enemy_hp = mini(state.enemy_hp + amount, state.enemy_max_hp)
		actual = state.enemy_hp - before
	if actual > 0:
		_emit(VisualCommand.Type.HEAL_APPLIED, target_is_player, -1, -1, -1, actual, "")
	return actual


func _damage_unit(target_is_player: bool, slot_idx: int, amount: int) -> int:
	if amount <= 0:
		return 0
	var board: Array[CardInstance] = state.player_board if target_is_player else state.enemy_board
	if slot_idx < 0 or slot_idx >= board.size() or board[slot_idx] == null:
		return 0
	var u: CardInstance = board[slot_idx]
	if u.has_divine_shield:
		u.has_divine_shield = false
		_emit(VisualCommand.Type.SHIELD_BROKEN, target_is_player, slot_idx, -1, u.instance_id, 0, "")
		return 0
	var dealt: int = u.take_damage(amount)
	if dealt > 0:
		_emit(VisualCommand.Type.DAMAGE_DEALT, not target_is_player, slot_idx, -1, u.instance_id, dealt, "")
		_advance_env_progress_for_side(not target_is_player, ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS, dealt)
	return dealt


func _cleanup_dead_units() -> void:
	for side_idx in range(2):
		var is_p: bool = (side_idx == 0)
		var board: Array[CardInstance] = state.player_board if is_p else state.enemy_board
		var discard: Array[CardDefinition] = state.player_discard if is_p else state.enemy_discard
		for i in range(board.size()):
			var u: CardInstance = board[i]
			if u != null and u.current_health <= 0:
				var had_deathrattle: bool = u.has_deathrattle()
				if u.creature_def != null:
					discard.append(u.creature_def)
				board[i] = null
				_emit(VisualCommand.Type.UNIT_DIED, is_p, i, u.instance_id, -1, 0, u.get_definition_id())
				_advance_env_progress_for_side(not is_p, ZoneEffect.ConditionType.ENEMY_KILLS, 1)
				if had_deathrattle:
					_emit(VisualCommand.Type.DEATHRATTLE_TRIGGERED, is_p, i, u.instance_id, -1, 1, "")
					draw_card(is_p)


func _can_side_accumulate_env(for_player: bool, prep: ZoneEffect) -> bool:
	if prep == null:
		return false
	if state.player_half_env == null and state.enemy_half_env == null:
		return true
	if prep.replace_mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY:
		return state.player_half_env == null if for_player else state.enemy_half_env == null
	return state.player_half_env == null or state.enemy_half_env == null


func _advance_env_progress_for_side(for_player: bool, cond: ZoneEffect.ConditionType, amount: int) -> void:
	if amount <= 0:
		return
	var prep: ZoneEffect = state.player_prepared_env if for_player else state.enemy_prepared_env
	if not _can_side_accumulate_env(for_player, prep):
		return
	if prep.condition_type == cond and not prep.is_ready_to_activate():
		var prev: int = prep.current_progress
		prep.current_progress = mini(prep.target_count, prep.current_progress + amount)
		if prep.current_progress != prev:
			_emit(VisualCommand.Type.ENV_PROGRESS, for_player, -1, -1, -1, prep.current_progress, prep.id)


func _process_environment_turn(for_player: bool) -> void:
	var active_env: ZoneEffect = state.player_half_env if for_player else state.enemy_half_env
	if active_env == null or active_env.owner_is_player != for_player:
		return

	var pwr: int = maxi(1, active_env.power)
	var is_own_half: bool = (active_env.replace_mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY)

	if is_own_half:
		var ally_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
		if active_env.effect_id.contains("buff"):
			for i in range(ally_board.size()):
				var u: CardInstance = ally_board[i]
				if u != null:
					u.current_attack += pwr
					u.current_health += pwr
					u.max_health += pwr
		else:
			_heal_hero(for_player, pwr)
		_emit(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, pwr, active_env.id)
	else:
		var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
		var total_dealt: int = 0
		for i in range(opp_board.size()):
			if opp_board[i] != null:
				total_dealt += _damage_unit(not for_player, i, pwr)
		_cleanup_dead_units()
		_emit(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, total_dealt, active_env.id)

	active_env.remaining_turns -= 1
	if not is_own_half:
		if state.player_half_env != null:
			state.player_half_env.remaining_turns = active_env.remaining_turns
		if state.enemy_half_env != null:
			state.enemy_half_env.remaining_turns = active_env.remaining_turns

	if active_env.remaining_turns <= 0:
		if is_own_half:
			if for_player:
				state.player_half_env = null
			else:
				state.enemy_half_env = null
			_emit(VisualCommand.Type.ENV_EXPIRED, for_player, -1, -1, -1, 0, active_env.id)
		else:
			state.player_half_env = null
			state.enemy_half_env = null
			_emit(VisualCommand.Type.ENV_EXPIRED, true, -1, -1, -1, 0, active_env.id)
			_emit(VisualCommand.Type.ENV_EXPIRED, false, -1, -1, -1, 0, active_env.id)

	_check_game_over()


func _check_game_over() -> void:
	if state.game_over:
		return
	if state.player_hp <= 0 or state.enemy_hp <= 0:
		state.game_over = true
		state.player_won = state.enemy_hp <= 0 and state.player_hp > 0
		_emit(VisualCommand.Type.GAME_OVER, state.player_won, -1, -1, -1, 0, "")


func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
