class_name EnemyAI
extends RefCounted


static func execute_turn(sys: ActionSystem) -> Array[String]:
	var logs: Array[String] = []
	var state: BattleState = sys.state
	if state.game_over:
		return logs

	if state.enemy_prepared_env != null and state.enemy_prepared_env.is_ready_to_activate():
		if sys.activate_prepared_environment(false):
			logs.append("ENV_ACTIVATED")

	_cast_spells_by_phase(sys, true, logs)
	_play_creatures_on_curve(sys, logs)
	_cast_spells_by_phase(sys, false, logs)

	for slot_idx in range(state.enemy_board.size()):
		if state.game_over:
			break
		var unit: CardInstance = state.enemy_board[slot_idx]
		if unit == null or unit.actions_left <= 0 or unit.is_stunned or unit.current_attack <= 0:
			continue
		var target_slot: int = _pick_attack_target(state, unit)
		if sys.attack(false, slot_idx, target_slot):
			logs.append("ATTACK:%d->%d" % [slot_idx, target_slot])

	return logs


static func _cast_spells_by_phase(sys: ActionSystem, prep_phase: bool, logs: Array[String]) -> void:
	var state: BattleState = sys.state
	for slot_idx in range(state.enemy_board.size()):
		if state.game_over:
			break
		var unit: CardInstance = state.enemy_board[slot_idx]
		if unit == null or not unit.can_cast_bound_spell(state.enemy_mana):
			continue
		var is_prep: bool = _is_preparation_spell(unit.bound_spell)
		if is_prep != prep_phase:
			continue
		if unit.bound_spell.effect_type == SpellDefinition.EffectType.DRAW_CARDS:
			if state.enemy_hand.size() >= state.config.hand_limit:
				continue
		var target_id: int = _pick_spell_target(state, unit)
		if target_id != -2 and sys.cast_unit_spell(false, slot_idx, target_id):
			logs.append("SPELL_CAST:" + unit.bound_spell.id)


static func _is_preparation_spell(sp: SpellDefinition) -> bool:
	if sp == null:
		return false
	return (
		sp.effect_type == SpellDefinition.EffectType.DRAW_CARDS
		or sp.effect_type == SpellDefinition.EffectType.STUN_CONTROL
		or sp.effect_type == SpellDefinition.EffectType.BUFF_STATS
	)


static func _play_creatures_on_curve(sys: ActionSystem, logs: Array[String]) -> void:
	var state: BattleState = sys.state
	while not state.game_over:
		var empty_slot: int = _find_empty_slot(state.enemy_board)
		if empty_slot == -1:
			break
		var best_hand_idx: int = -1
		var best_cost: int = -1
		for i in range(state.enemy_hand.size()):
			var c: CardInstance = state.enemy_hand[i]
			if c.current_mana_cost <= state.enemy_mana and c.current_mana_cost > best_cost:
				best_cost = c.current_mana_cost
				best_hand_idx = i
		if best_hand_idx == -1:
			break
		var chosen: CardInstance = state.enemy_hand[best_hand_idx]
		if sys.play_creature(false, best_hand_idx, empty_slot):
			logs.append("SUMMON:" + chosen.creature_def.id)
		else:
			break


static func _find_empty_slot(board: Array[CardInstance]) -> int:
	for i in range(board.size()):
		if board[i] == null:
			return i
	return -1


static func _has_any_unit(board: Array[CardInstance]) -> bool:
	for u in board:
		if u != null and u.current_health > 0:
			return true
	return false


static func _can_pop_shield_with_attack(state: BattleState) -> bool:
	for u in state.enemy_board:
		if u != null and u.actions_left > 0 and not u.is_stunned and u.current_attack > 0:
			return true
	return false


static func _pick_spell_target(state: BattleState, caster: CardInstance) -> int:
	var sp: SpellDefinition = caster.bound_spell
	if sp == null:
		return -2

	if sp.target_type == SpellDefinition.TargetType.NONE:
		return -1

	if sp.target_type == SpellDefinition.TargetType.ENEMY_HERO:
		return -1

	if sp.target_type == SpellDefinition.TargetType.ALL_ENEMIES:
		return -1 if _has_any_unit(state.player_board) else -2

	if sp.target_type == SpellDefinition.TargetType.ALLY_UNIT or sp.effect_type == SpellDefinition.EffectType.BUFF_STATS:
		var best_ally: CardInstance = null
		var best_score: int = -999
		for u in state.enemy_board:
			if u == null:
				continue
			var score: int = u.current_health + (4 if u.has_taunt() else 0) + (2 if u.has_divine_shield else 0) + (2 if u.actions_left > 0 else 0)
			if score > best_score:
				best_score = score
				best_ally = u
		return best_ally.instance_id if best_ally != null else -2

	if sp.effect_type == SpellDefinition.EffectType.STUN_CONTROL:
		var best_stun_target: CardInstance = null
		var best_threat: int = 0
		for u in state.player_board:
			if u == null or u.is_stunned:
				continue
			var threat: int = _evaluate_unit_threat(u)
			if threat > best_threat:
				best_threat = threat
				best_stun_target = u
		return best_stun_target.instance_id if best_stun_target != null else -2

	var is_lifesteal: bool = sp.effect_type == SpellDefinition.EffectType.HEAL_LIFESTEAL or caster.has_lifesteal()
	var power: int = caster.get_bound_spell_power()
	var best_dmg_target: CardInstance = null
	var best_dmg_score: int = -999

	for u in state.player_board:
		if u == null:
			continue
		if u.has_divine_shield:
			if is_lifesteal:
				continue
			if not _can_pop_shield_with_attack(state) and not u.has_taunt():
				continue
		var score: int = _evaluate_unit_threat(u)
		if u.has_divine_shield:
			score -= 10
		elif u.current_health <= power:
			score += 6
		if score > best_dmg_score:
			best_dmg_score = score
			best_dmg_target = u

	if best_dmg_target != null and best_dmg_score > 0:
		return best_dmg_target.instance_id
	return -2


static func _pick_attack_target(state: BattleState, attacker: CardInstance) -> int:
	var taunt_slots: Array[int] = []
	for i in range(state.player_board.size()):
		var u: CardInstance = state.player_board[i]
		if u != null and u.has_taunt():
			taunt_slots.append(i)

	if not taunt_slots.is_empty():
		var best_taunt: int = taunt_slots[0]
		var best_taunt_score: int = -999
		for idx in taunt_slots:
			var t_unit: CardInstance = state.player_board[idx]
			var score: int = 20 - t_unit.current_health
			if t_unit.has_divine_shield:
				score = 25 if attacker.current_attack == 1 else (score - 8)
			if score > best_taunt_score:
				best_taunt_score = score
				best_taunt = idx
		return best_taunt

	var total_enemy_atk: int = 0
	for u in state.enemy_board:
		if u != null and u.actions_left > 0 and not u.is_stunned:
			total_enemy_atk += u.current_attack
	if total_enemy_atk >= state.player_hp:
		return -1

	var best_slot: int = -1
	var best_score: int = 2
	for i in range(state.player_board.size()):
		var u: CardInstance = state.player_board[i]
		if u == null:
			continue
		var score: int = _evaluate_unit_threat(u)
		if u.has_divine_shield:
			score = 4 if attacker.current_attack == 1 else (score - 6)
		elif u.current_health <= attacker.current_attack:
			score += 5
		if score > best_score:
			best_score = score
			best_slot = i

	return best_slot


static func _evaluate_unit_threat(u: CardInstance) -> int:
	var threat: int = u.current_attack * 2 + u.turns_on_board * 2
	if u.bound_spell != null:
		threat += u.get_bound_spell_power() * 2
		if u.spell_cooldown_left == 0:
			threat += 3
	if u.has_lifesteal():
		threat += 3
	if u.has_deathrattle():
		threat -= 1
	return threat
