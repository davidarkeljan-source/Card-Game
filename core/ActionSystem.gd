class_name ActionSystem extends RefCounted

var state: BattleState
var spell_db: Dictionary = {}
var commands: Array[VisualCommand] = []


func _init(p_state: BattleState, p_spell_db: Dictionary = {}) -> void:
	state = p_state
	spell_db = p_spell_db


func pop_commands() -> Array[VisualCommand]:
	var out: Array[VisualCommand] = commands.duplicate()
	commands.clear()
	return out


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
	commands.append(VisualCommand.make(VisualCommand.Type.TURN_STARTED, for_player, -1, -1, -1, state.turn_number))

	_process_environment_turn(for_player)
	if state.game_over:
		return

	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	for unit in board:
		if unit != null:
			unit.turns_on_board += 1
			unit.actions_left = 0 if unit.is_stunned else 1
			if unit.spell_cooldown_left > 0:
				unit.spell_cooldown_left -= 1

	draw_card(for_player)


func end_turn(for_player: bool) -> void:
	if state.game_over:
		return
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	for unit in board:
		if unit != null:
			unit.is_stunned = false


func _process_environment_turn(for_player: bool) -> void:
	var target_half_env: ZoneEffect = state.enemy_half_env if for_player else state.player_half_env
	var target_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board

	if target_half_env != null and target_half_env.owner_is_player == for_player:
		var dmg: int = maxi(1, target_half_env.power)
		var hit_any: bool = false
		for u in target_board:
			if u != null and u.current_health > 0:
				hit_any = true
				var actual: int = u.take_damage(dmg)
				if actual == 0 and dmg > 0:
					commands.append(VisualCommand.make(VisualCommand.Type.SHIELD_BROKEN, not for_player, -1, u.instance_id))
				elif actual > 0:
					commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, for_player, -1, u.instance_id, -1, actual, target_half_env.id))
		if hit_any:
			commands.append(VisualCommand.make(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, dmg, target_half_env.id))
			run_death_reaper()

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


func draw_card(for_player: bool) -> void:
	var deck: Array[CardDefinition] = state.player_deck if for_player else state.enemy_deck
	var discard: Array[CardDefinition] = state.player_discard if for_player else state.enemy_discard
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	if deck.is_empty():
		if discard.is_empty():
			return
		deck.append_array(discard)
		discard.clear()
		deck.shuffle()
		commands.append(VisualCommand.make(VisualCommand.Type.DECK_RESHUFFLED, for_player))
	var def: CardDefinition = deck.pop_back()
	if hand.size() >= state.config.hand_limit:
		discard.append(def)
		commands.append(VisualCommand.make(VisualCommand.Type.CARD_BURNED, for_player, -1, -1, -1, 0, def.id))
		return
	var spell: SpellDefinition = spell_db.get(def.default_spell_id, null)
	var inst := CardInstance.create_creature(state.allocate_id(), def, for_player, spell)
	hand.append(inst)
	commands.append(VisualCommand.make(VisualCommand.Type.CARD_DRAWN, for_player, inst.instance_id, -1, -1, 0, def.id))


func play_creature(for_player: bool, hand_index: int, slot_index: int) -> bool:
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var mana: int = state.player_mana if for_player else state.enemy_mana
	if hand_index < 0 or hand_index >= hand.size():
		return false
	if slot_index < 0 or slot_index >= board.size() or board[slot_index] != null:
		return false
	var card: CardInstance = hand[hand_index]
	if card.current_mana_cost > mana:
		return false

	if for_player:
		state.player_mana -= card.current_mana_cost
	else:
		state.enemy_mana -= card.current_mana_cost
	hand.remove_at(hand_index)
	card.turns_on_board = 0
	card.actions_left = 1 if card.creature_def.tags.has("charge") else 0
	if card.bound_spell == null and card.creature_def.default_spell_id != "":
		card.bound_spell = spell_db.get(card.creature_def.default_spell_id, null)
	card.spell_cooldown_left = 0
	board[slot_index] = card
	commands.append(VisualCommand.make(VisualCommand.Type.CREATURE_SUMMONED, for_player, card.instance_id, -1, slot_index, 0, card.creature_def.id))
	return true


func cast_unit_spell(for_player: bool, caster_slot: int, target_id: int = -1) -> bool:
	var board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var mana: int = state.player_mana if for_player else state.enemy_mana
	if caster_slot < 0 or caster_slot >= board.size():
		return false
	var caster: CardInstance = board[caster_slot]
	if caster == null or not caster.can_cast_bound_spell(mana):
		return false

	var sp: SpellDefinition = caster.bound_spell
	if not _is_valid_spell_target(for_player, sp, target_id):
		return false

	var power: int = caster.get_bound_spell_power()
	if for_player:
		state.player_mana -= sp.mana_cost
	else:
		state.enemy_mana -= sp.mana_cost

	caster.spell_cooldown_left = maxi(1, sp.cooldown_turns)
	commands.append(VisualCommand.make(VisualCommand.Type.SPELL_CAST, for_player, caster.instance_id, target_id, caster_slot, power, sp.id))

	match sp.effect_type:
		SpellDefinition.EffectType.DAMAGE:
			var dealt: int = _apply_damage_to_target(for_player, target_id, power)
			if dealt > 0 and caster.has_lifesteal():
				_heal_hero(for_player, dealt)
		SpellDefinition.EffectType.HEAL_LIFESTEAL:
			var dealt_ls: int = _apply_damage_to_target(for_player, target_id, power)
			if dealt_ls > 0:
				_heal_hero(for_player, dealt_ls)
		SpellDefinition.EffectType.DRAW_CARDS:
			for i in range(maxi(1, power)):
				draw_card(for_player)
		SpellDefinition.EffectType.STUN_CONTROL:
			var unit: CardInstance = state.find_unit_by_id(target_id)
			if unit != null:
				unit.is_stunned = true
		SpellDefinition.EffectType.BUFF_STATS:
			var ally: CardInstance = state.find_unit_by_id(target_id)
			if ally != null:
				ally.current_attack += power
				ally.current_health += power
				ally.max_health += power
	run_death_reaper()
	return true


func attack(for_player: bool, attacker_slot: int, target_slot: int) -> bool:
	var my_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	if attacker_slot < 0 or attacker_slot >= my_board.size():
		return false
	var attacker: CardInstance = my_board[attacker_slot]
	if attacker == null or attacker.actions_left <= 0 or attacker.is_stunned or attacker.current_attack <= 0:
		return false

	var has_taunt: bool = false
	for u in opp_board:
		if u != null and u.has_taunt():
			has_taunt = true
			break

	if target_slot < 0:
		if has_taunt and not attacker.creature_def.tags.has("flying"):
			return false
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
	if has_taunt and not defender.has_taunt() and not attacker.creature_def.tags.has("flying"):
		return false

	attacker.actions_left -= 1
	var dmg_to_defender: int = attacker.current_attack
	var dmg_to_attacker: int = defender.current_attack
	commands.append(VisualCommand.make(VisualCommand.Type.ATTACK_EXECUTED, for_player, attacker.instance_id, defender.instance_id, target_slot, dmg_to_defender))

	var actual_to_def: int = defender.take_damage(dmg_to_defender)
	if actual_to_def == 0 and dmg_to_defender > 0:
		commands.append(VisualCommand.make(VisualCommand.Type.SHIELD_BROKEN, not for_player, attacker.instance_id, defender.instance_id))
	elif actual_to_def > 0:
		_on_damage_to_enemy_units(for_player, actual_to_def)
		if attacker.has_lifesteal():
			_heal_hero(for_player, actual_to_def)

	var actual_to_atk: int = attacker.take_damage(dmg_to_attacker)
	if actual_to_atk == 0 and dmg_to_attacker > 0:
		commands.append(VisualCommand.make(VisualCommand.Type.SHIELD_BROKEN, for_player, defender.instance_id, attacker.instance_id))
	elif actual_to_atk > 0:
		_on_damage_to_enemy_units(not for_player, actual_to_atk)
		if defender.has_lifesteal():
			_heal_hero(not for_player, actual_to_atk)

	run_death_reaper()
	return true


func activate_prepared_environment(for_player: bool) -> bool:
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
					discard.append(u.creature_def)
					board[i] = null
					commands.append(VisualCommand.make(VisualCommand.Type.UNIT_DIED, side, u.instance_id, -1, i))
					_on_unit_killed(not side)
					_trigger_deathrattle(u, side)

	if state.player_hp <= 0 or state.enemy_hp <= 0:
		state.game_over = true
		state.player_won = state.enemy_hp <= 0 and state.player_hp > 0
		commands.append(VisualCommand.make(VisualCommand.Type.GAME_OVER, state.player_won))


func _trigger_deathrattle(unit: CardInstance, owner_is_player: bool) -> void:
	if unit == null or unit.creature_def == null:
		return
	if unit.creature_def.tags.has("deathrattle_draw"):
		commands.append(VisualCommand.make(VisualCommand.Type.DEATHRATTLE_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, 1, "deathrattle_draw"))
		draw_card(owner_is_player)


func _on_damage_to_enemy_units(attacker_is_player: bool, amount: int) -> void:
	if amount <= 0 or not state.can_accumulate_env_progress():
		return
	var prep: ZoneEffect = state.player_prepared_env if attacker_is_player else state.enemy_prepared_env
	if prep != null and prep.condition_type == ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS:
		prep.register_progress(amount)
		commands.append(VisualCommand.make(VisualCommand.Type.ENV_PROGRESS, attacker_is_player, -1, -1, -1, prep.current_progress))


func _on_unit_killed(killer_is_player: bool) -> void:
	if not state.can_accumulate_env_progress():
		return
	var prep: ZoneEffect = state.player_prepared_env if killer_is_player else state.enemy_prepared_env
	if prep != null and prep.condition_type == ZoneEffect.ConditionType.ENEMY_KILLS:
		prep.register_progress(1)
		commands.append(VisualCommand.make(VisualCommand.Type.ENV_PROGRESS, killer_is_player, -1, -1, -1, prep.current_progress))


func _apply_damage_to_target(for_player: bool, target_id: int, amount: int) -> int:
	if target_id < 0:
		_damage_hero(not for_player, amount)
		return amount
	var unit: CardInstance = state.find_unit_by_id(target_id)
	if unit != null:
		var target_is_player_unit: bool = state.is_unit_on_player_board(target_id)
		var actual: int = unit.take_damage(amount)
		if actual == 0 and amount > 0:
			commands.append(VisualCommand.make(VisualCommand.Type.SHIELD_BROKEN, target_is_player_unit, -1, target_id))
		elif actual > 0:
			commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, for_player, -1, target_id, -1, actual))
			if target_is_player_unit != for_player:
				_on_damage_to_enemy_units(for_player, actual)
		return actual
	return 0


func _damage_hero(target_is_player: bool, amount: int) -> void:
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
			return enemy_unit != null and enemy_unit.owner_is_player != for_player
		SpellDefinition.TargetType.ALLY_UNIT:
			if target_id < 0:
				return false
			var ally_unit: CardInstance = state.find_unit_by_id(target_id)
			return ally_unit != null and ally_unit.owner_is_player == for_player
		SpellDefinition.TargetType.ANY_UNIT:
			return target_id >= 0 and state.find_unit_by_id(target_id) != null
	return false
