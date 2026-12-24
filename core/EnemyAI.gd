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
			logs.append("ENV_ACTIVATED")

	## 2. Сброс опасных проклятий из руки, если мало ХП или есть свободная мана
	_handle_hand_curses(sys, logs)

	## 3. Подготовительные умения (добор, контроль, баффы) до призыва новых существ
	_cast_board_spells(sys, logs, true)

	## 4. Призыв существ с учётом кривой маны и поглощения (absorb / magnetic)
	_play_creatures_on_curve(sys, logs)

	## 5. Боевые заклинания (включая существ с spell_rush / quickcast)
	_cast_board_spells(sys, logs, false)

	## 6. Атаки существами на столе с приоритетом угроз
	for slot_idx in range(state.enemy_board.size()):
		if state.game_over:
			break
		var unit: CardInstance = state.enemy_board[slot_idx]
		if unit == null or unit.actions_left <= 0 or unit.is_stunned or unit.is_dormant() or unit.current_attack <= 0:
			continue
		var target_slot: int = _pick_attack_target(sys, unit)
		if target_slot == -999:
			continue
		if sys.attack(false, slot_idx, target_slot):
			logs.append("ATTACK:%d->%d" % [slot_idx, target_slot])

	return logs


static func _handle_hand_curses(sys: ActionSystem, logs: Array[String]) -> void:
	var state: BattleState = sys.state
	for i in range(state.enemy_hand.size() - 1, -1, -1):
		if i >= state.enemy_hand.size():
			continue
		var card: CardInstance = state.enemy_hand[i]
		if card == null:
			continue
		if card.is_curse or sys._has_prop(card, "abyssal_curse_token") or sys._has_prop(card, "abyssal_curse"):
			var should_cleanse: bool = state.enemy_hp <= 12 or state.enemy_mana >= card.current_mana_cost + 2
			if should_cleanse and card.current_mana_cost <= state.enemy_mana:
				var empty_slot: int = _find_empty_slot(state.enemy_board)
				if empty_slot != -1 and sys.play_creature(false, i, empty_slot):
					logs.append("CURSE_CLEANSED:" + card.get_definition_id())


static func _play_creatures_on_curve(sys: ActionSystem, logs: Array[String]) -> void:
	var state: BattleState = sys.state
	while not state.game_over:
		var best_hand_idx: int = -1
		var best_score: float = -9999.0

		for i in range(state.enemy_hand.size()):
			var card: CardInstance = state.enemy_hand[i]
			if card == null or card.current_mana_cost > state.enemy_mana:
				continue
			if card.is_curse or sys._has_prop(card, "abyssal_curse_token") or sys._has_prop(card, "abyssal_curse"):
				continue

			var target_slot: int = _choose_summon_slot(sys, card)
			if target_slot == -1:
				continue

			var score: float = float(card.current_mana_cost * 3 + card.current_attack + card.current_health)
			if card.has_rush() or card.has_charge() or card.has_spell_rush():
				score += 2.5
			if sys._has_prop(card, "unlock_mana") and state.enemy_locked_mana > 0:
				score += 5.0
			if sys._has_prop(card, "finale") and card.current_mana_cost == state.enemy_mana:
				score += 3.0
			if sys._has_prop(card, "combo") and state.cards_played_this_turn > 0:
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
		logs.append("SUMMON:" + chosen.get_definition_id())


static func _choose_summon_slot(sys: ActionSystem, card: CardInstance) -> int:
	var board: Array[CardInstance] = sys.state.enemy_board
	## Если у карты поглощение / магнетизм — ищем лучшего союзника для слияния
	if card.has_magnetic():
		var best_ally_slot: int = -1
		var best_ally_score: int = -1
		for i in range(board.size()):
			var ally: CardInstance = board[i]
			if ally != null and not ally.is_dormant():
				var ally_score: int = ally.current_health + (100 if not ally.fire_mage_spent else 0)
				if ally_score > best_ally_score:
					best_ally_score = ally_score
					best_ally_slot = i
		if best_ally_slot != -1:
			return best_ally_slot

	## Для усиления соседей (adj_buff) выбираем слот с максимумом соседей
	if sys._has_prop(card, "adj_buff"):
		var best_adj_slot: int = -1
		var best_neighbors: int = 0
		for i in range(board.size()):
			if board[i] != null:
				continue
			var neighbors: int = 0
			if i > 0 and board[i - 1] != null and not board[i - 1].is_dormant():
				neighbors += 1
			if i + 1 < board.size() and board[i + 1] != null and not board[i + 1].is_dormant():
				neighbors += 1
			if neighbors > best_neighbors:
				best_neighbors = neighbors
				best_adj_slot = i
		if best_adj_slot != -1:
			return best_adj_slot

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
			logs.append("SPELL_CAST:%s:%s" % [unit.get_definition_id(), sp.id])


static func _find_empty_slot(board: Array[CardInstance]) -> int:
	for i in range(board.size()):
		if board[i] == null:
			return i
	return -1


static func _pick_spell_target(sys: ActionSystem, caster: CardInstance, sp: SpellDefinition) -> int:
	var state: BattleState = sys.state
	var power: int = sys.get_effective_spell_power(caster)
	var caster_spell_poison: bool = caster.has_spell_poisonous()

	match sp.target_type:
		SpellDefinition.TargetType.NONE:
			return -1
		SpellDefinition.TargetType.ALL_ENEMIES:
			for u in state.player_board:
				if u != null and not u.is_dormant():
					return -1
			return -999
		SpellDefinition.TargetType.ENEMY_HERO:
			return -1
		SpellDefinition.TargetType.ALLY_UNIT:
			var best_ally: CardInstance = null
			var best_ally_score: float = -1.0
			for u in state.enemy_board:
				if u == null or u.is_dormant():
					continue
				var s: float = float(u.current_attack + u.current_health)
				if u.has_taunt() or u.has_lifesteal():
					s += 2.0
				if u.has_divine_shield:
					s += 1.5
				if u.bound_spell != null and not u.fire_mage_spent:
					s += 1.5
				if u.fire_mage_spent:
					s -= 3.0
				if s > best_ally_score:
					best_ally_score = s
					best_ally = u
			return best_ally.instance_id if best_ally != null else -999
		SpellDefinition.TargetType.ENEMY_UNIT, SpellDefinition.TargetType.ANY_UNIT:
			if sp.effect_type == SpellDefinition.EffectType.STUN_CONTROL:
				var best_stun: CardInstance = null
				var best_stun_score: float = -1.0
				for u in state.player_board:
					if u == null or u.is_stunned or u.is_dormant() or u.has_stealth or u.has_elusive():
						continue
					var sc: float = float(u.current_attack * 2 + u.turns_on_board * 2)
					if u.bound_spell != null:
						sc += float(sys.get_effective_spell_power(u)) + (2.0 if u.spell_cooldown_left == 0 else 0.0)
					if sys._has_prop(u, "fire_mage_charge"):
						sc += 6.0
					if sc > best_stun_score:
						best_stun_score = sc
						best_stun = u
				return best_stun.instance_id if best_stun != null else -999

			var best_enemy: CardInstance = null
			var best_score: float = 0.0
			for u in state.player_board:
				if u == null or u.is_dormant() or u.has_stealth or u.has_elusive():
					continue
				if u.has_divine_shield and sp.effect_type == SpellDefinition.EffectType.HEAL_LIFESTEAL:
					continue
				var sc: float = float(u.current_attack * 2 + u.turns_on_board * 2)
				if u.bound_spell != null:
					sc += float(sys.get_effective_spell_power(u)) * 1.5 + (2.0 if u.spell_cooldown_left == 0 else 0.0)
				if sys._has_prop(u, "fire_mage_charge"):
					sc += 8.0
				if u.has_poisonous() or u.has_spell_poisonous():
					sc += 5.0
				if u.has_lifesteal() or u.has_spell_lifesteal():
					sc += 3.0

				if u.has_divine_shield:
					sc -= 3.5
				elif power >= u.current_health or caster_spell_poison:
					sc += 5.0
				else:
					if u.has_frenzy() and not u.frenzy_triggered:
						sc -= 3.5
					if sys._has_prop(u, "enrage"):
						sc -= 2.5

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
	var can_hit_hero: bool = not (attacker.turns_on_board == 0 and attacker.has_rush() and not attacker.has_charge())
	var taunt_slots: Array[int] = []
	var best_slot: int = -1
	var best_score: float = -999.0

	var attacker_value: float = float(attacker.current_attack + attacker.current_health)
	if attacker.bound_spell != null:
		attacker_value += float(sys.get_effective_spell_power(attacker)) * 1.5 + (2.0 if attacker.spell_cooldown_left == 0 else 0.0)
	if attacker.has_reborn and not attacker.reborn_used:
		attacker_value *= 0.4

	for i in range(state.player_board.size()):
		var u: CardInstance = state.player_board[i]
		if u == null or u.is_dormant() or u.has_stealth:
			continue
		if u.has_taunt():
			taunt_slots.append(i)

		var threat: float = float(u.current_attack * 2 + u.turns_on_board * 2)
		if u.bound_spell != null:
			threat += float(sys.get_effective_spell_power(u)) * 1.5 + (2.0 if u.spell_cooldown_left == 0 else 0.0)
		if sys._has_prop(u, "fire_mage_charge"):
			threat += 10.0
		if u.has_poisonous() or u.has_spell_poisonous() or u.has_lifesteal():
			threat += 4.0

		var kills_def: bool = (not u.has_divine_shield) and (attacker.current_attack >= u.current_health or attacker.has_poisonous())
		var attacker_dies: bool = (not attacker.has_divine_shield) and (u.current_attack >= attacker.current_health or u.has_poisonous())

		if u.has_divine_shield:
			threat += 1.5 if attacker.current_attack == 1 else -2.5
		elif kills_def:
			threat += 5.0
		else:
			if u.has_frenzy() and not u.frenzy_triggered:
				threat -= 4.5
			if sys._has_prop(u, "enrage"):
				threat -= 3.5

		if attacker_dies:
			var penalty_mult: float = 0.85 if u.has_poisonous() else 0.55
			threat -= attacker_value * penalty_mult
			if u.has_deathrattle() and not (attacker.has_reborn and not attacker.reborn_used):
				threat -= 1.0
		elif u.current_attack > 0 and not attacker.has_divine_shield:
			threat -= float(u.current_attack) * 0.35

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

	if can_hit_hero:
		var total_hero_atk: int = 0
		for e in state.enemy_board:
			if e != null and e.actions_left > 0 and not e.is_stunned and not e.is_dormant() and e.current_attack > 0:
				var e_can_hit_hero: bool = not (e.turns_on_board == 0 and e.has_rush() and not e.has_charge())
				if e_can_hit_hero:
					total_hero_atk += e.current_attack
		if total_hero_atk >= state.player_hp:
			return -1

	if best_slot != -1 and (not can_hit_hero or best_score >= 3.0):
		return best_slot
	return -1 if can_hit_hero else -999
