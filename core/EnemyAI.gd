class_name EnemyAI
extends RefCounted

static func execute_turn(sys: ActionSystem) -> Array[String]:
	var logs: Array[String] = []
	var state: BattleState = sys.state
	if state.game_over:
		return logs

	## 1. Активация готового окружения Алтаря
	if state.enemy_prepared_env != null and state.enemy_prepared_env.is_ready_to_activate():
		if sys.activate_prepared_environment(false):
			logs.append("Босс активировал карту окружения!")

	## 2. Сброс опасных проклятий из руки, если мало ХП или есть свободная мана
	_handle_hand_curses(sys, logs)

	## 3. Подготовительные умения (добор, контроль, баффы) до призыва новых существ
	_cast_board_spells(sys, logs, true)

	## 4. Призыв существ с учётом кривой маны и поглощения (gluttony_absorb / magnetic)
	_play_creatures_on_curve(sys, logs)

	## 5. Боевые заклинания (включая существ с rush_spell / quickcast, только что вышедших на стол)
	_cast_board_spells(sys, logs, false)

	## 6. Атаки существами на столе с приоритетом угроз
	for slot_idx in range(state.enemy_board.size()):
		if state.game_over:
			break
		var unit: CardInstance = state.enemy_board[slot_idx]
		if unit == null or unit.actions_left <= 0 or unit.is_stunned or sys._is_unit_dormant(unit) or unit.current_attack <= 0:
			continue
		var target_slot: int = _pick_attack_target(sys, unit)
		if sys.attack(false, slot_idx, target_slot):
			if target_slot == -1:
				logs.append("%s босса атакует тебя на %d урона!" % [unit.get_definition_id(), unit.current_attack])
			else:
				logs.append("%s босса атакует твой слот %d" % [unit.get_definition_id(), target_slot + 1])

	return logs


static func _handle_hand_curses(sys: ActionSystem, logs: Array[String]) -> void:
	var state: BattleState = sys.state
	for i in range(state.enemy_hand.size() - 1, -1, -1):
		if i >= state.enemy_hand.size():
			continue
		var card: CardInstance = state.enemy_hand[i]
		if card == null:
			continue
		var rt: Dictionary = sys._get_rt(card)
		if bool(rt.get("is_curse", false)) or sys._has_prop(card, "abyssal_curse_token"):
			var should_cleanse: bool = state.enemy_hp <= 12 or state.enemy_mana >= card.current_mana_cost + 2
			if should_cleanse and card.current_mana_cost <= state.enemy_mana:
				if sys.play_creature(false, i, 0):
					logs.append("Босс развеял проклятие из руки!")


static func _play_creatures_on_curve(sys: ActionSystem, logs: Array[String]) -> void:
	var state: BattleState = sys.state
	while not state.game_over:
		var best_hand_idx: int = -1
		var best_score: float = -9999.0

		for i in range(state.enemy_hand.size()):
			var card: CardInstance = state.enemy_hand[i]
			if card == null or card.current_mana_cost > state.enemy_mana:
				continue
			var rt: Dictionary = sys._get_rt(card)
			if bool(rt.get("is_curse", false)) or sys._has_prop(card, "abyssal_curse_token"):
				continue

			var target_slot: int = _choose_summon_slot(sys, card)
			if target_slot == -1:
				continue

			var score: float = float(card.current_mana_cost * 3 + card.current_attack + card.current_health)
			if sys._has_prop(card, "rush_attack") or sys._has_prop(card, "rush_spell"):
				score += 2.5
			if sys._has_prop(card, "unlock_mana") and int(sys._locked_mana.get(false, 0)) > 0:
				score += 5.0
			if sys._has_prop(card, "finale") and card.current_mana_cost == state.enemy_mana:
				score += 3.0
			if sys._has_prop(card, "combo") and int(sys._cards_played_this_turn.get(false, 0)) > 0:
				score += 2.0

			if score > best_score:
				best_score = score
				best_hand_idx = i

		if best_hand_idx == -1:
			break
		var chosen: CardInstance = state.enemy_hand[best_hand_idx]
		var slot: int = _choose_summon_slot(sys, chosen)
		if slot == -1 or not sys.play_creature(false, best_hand_idx, slot):
			break
		logs.append("Босс призвал бойца: %s" % chosen.get_definition_id())


static func _choose_summon_slot(sys: ActionSystem, card: CardInstance) -> int:
	var board: Array[CardInstance] = sys.state.enemy_board
	## Если у карты поглощение / магнетизм — ищем лучшего союзника для слияния
	if sys._has_prop(card, "gluttony_absorb") or sys._has_prop(card, "magnetic"):
		var best_ally_slot: int = -1
		var best_ally_hp: int = -1
		for i in range(board.size()):
			var ally: CardInstance = board[i]
			if ally != null and not sys._is_unit_dormant(ally) and ally.current_health > best_ally_hp:
				best_ally_hp = ally.current_health
				best_ally_slot = i
		if best_ally_slot != -1:
			return best_ally_slot

	## Для ауры соседей ставим рядом с союзником
	if sys._has_prop(card, "adjacent_buff"):
		for i in range(board.size()):
			if board[i] == null:
				var has_left: bool = i > 0 and board[i - 1] != null
				var has_right: bool = i + 1 < board.size() and board[i + 1] != null
				if has_left or has_right:
					return i

	return _find_empty_slot(board)


static func _cast_board_spells(sys: ActionSystem, logs: Array[String], setup_only: bool) -> void:
	var state: BattleState = sys.state
	for slot_idx in range(state.enemy_board.size()):
		if state.game_over:
			break
		var unit: CardInstance = state.enemy_board[slot_idx]
		if unit == null or not sys.can_unit_cast_spell(unit, state.enemy_mana):
			continue
		var sp: SpellDefinition = unit.bound_spell
		var is_setup: bool = sp.effect_type in [
			SpellDefinition.EffectType.DRAW_CARDS,
			SpellDefinition.EffectType.STUN_CONTROL,
			SpellDefinition.EffectType.BUFF_STATS
		]
		if setup_only != is_setup:
			continue
		if sp.effect_type == SpellDefinition.EffectType.DRAW_CARDS and state.enemy_hand.size() >= state.config.hand_limit:
			continue

		var target_id: int = _pick_spell_target(sys, unit, sp)
		if target_id == -999:
			continue
		if sys.cast_unit_spell(false, slot_idx, target_id):
			logs.append("%s босса применил умение: %s" % [unit.get_definition_id(), sp.id])


static func _find_empty_slot(board: Array[CardInstance]) -> int:
	for i in range(board.size()):
		if board[i] == null:
			return i
	return -1


static func _pick_spell_target(sys: ActionSystem, caster: CardInstance, sp: SpellDefinition) -> int:
	var state: BattleState = sys.state
	var power: int = sys.get_effective_spell_power(caster)
	var caster_poison: bool = sys._has_prop(caster, "poisonous")

	match sp.target_type:
		SpellDefinition.TargetType.NONE:
			return -1
		SpellDefinition.TargetType.ALL_ENEMIES:
			for u in state.player_board:
				if u != null and not sys._is_unit_dormant(u):
					return -1
			return -999
		SpellDefinition.TargetType.ENEMY_HERO:
			return -1
		SpellDefinition.TargetType.ALLY_UNIT:
			var best_ally: CardInstance = null
			var best_ally_score: float = -1.0
			for u in state.enemy_board:
				if u == null or sys._is_unit_dormant(u):
					continue
				var s: float = float(u.current_attack + u.current_health)
				if u.has_taunt() or u.has_lifesteal():
					s += 2.0
				if s > best_ally_score:
					best_ally_score = s
					best_ally = u
			return best_ally.instance_id if best_ally != null else -999
		SpellDefinition.TargetType.ENEMY_UNIT, SpellDefinition.TargetType.ANY_UNIT:
			if sp.effect_type == SpellDefinition.EffectType.STUN_CONTROL:
				var best_stun: CardInstance = null
				var best_stun_score: float = -1.0
				for u in state.player_board:
					if u == null or u.is_stunned or sys._is_unit_dormant(u) or sys._is_unit_stealthed(u):
						continue
					var sc: float = float(u.current_attack * 2 + u.turns_on_board * 2)
					if sc > best_stun_score:
						best_stun_score = sc
						best_stun = u
				return best_stun.instance_id if best_stun != null else -999

			var best_enemy: CardInstance = null
			var best_score: float = 0.0
			for u in state.player_board:
				if u == null or sys._is_unit_dormant(u) or sys._is_unit_stealthed(u):
					continue
				if u.has_divine_shield and sp.effect_type == SpellDefinition.EffectType.HEAL_LIFESTEAL:
					continue
				var sc: float = float(u.current_attack * 2 + u.turns_on_board * 2)
				if sys._has_prop(u, "fire_mage_charge") or sys._has_prop(u, "poisonous"):
					sc += 6.0
				if u.has_divine_shield:
					sc -= 3.5
				elif power >= u.current_health or caster_poison:
					sc += 5.0
				if sc > best_score:
					best_score = sc
					best_enemy = u

			if best_enemy != null:
				return best_enemy.instance_id
			if sp.target_type == SpellDefinition.TargetType.ENEMY_UNIT and sp.effect_type != SpellDefinition.EffectType.HEAL_LIFESTEAL:
				return -1
			return -999
	return -999


static func _pick_attack_target(sys: ActionSystem, attacker: CardInstance) -> int:
	var state: BattleState = sys.state
	var taunt_slots: Array[int] = []
	var best_slot: int = -1
	var best_score: float = -999.0

	for i in range(state.player_board.size()):
		var u: CardInstance = state.player_board[i]
		if u == null or sys._is_unit_dormant(u) or sys._is_unit_stealthed(u):
			continue
		if u.has_taunt():
			taunt_slots.append(i)

		var threat: float = float(u.current_attack * 2 + u.turns_on_board * 2)
		if sys._has_prop(u, "fire_mage_charge"):
			threat += 10.0
		if sys._has_prop(u, "poisonous") or u.has_lifesteal():
			threat += 4.0
		if u.has_divine_shield:
			threat -= 1.5
		elif attacker.current_attack >= u.current_health or sys._has_prop(attacker, "poisonous"):
			threat += 4.5
		if threat > best_score:
			best_score = threat
			best_slot = i

	if not taunt_slots.is_empty():
		var best_taunt: int = taunt_slots[0]
		var best_taunt_hp: int = 999999
		for t_idx in taunt_slots:
			var t_unit: CardInstance = state.player_board[t_idx]
			if t_unit != null and t_unit.current_health < best_taunt_hp:
				best_taunt_hp = t_unit.current_health
				best_taunt = t_idx
		return best_taunt

	if best_slot != -1 and (best_score >= 4.0 or state.player_hp > attacker.current_attack):
		return best_slot
	return -1
