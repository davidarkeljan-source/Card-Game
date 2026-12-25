class_name AbilityResolver
extends RefCounted

## Статический модуль разрешения триггеров способностей без собственного состояния.
## Все изменения пишутся в BattleState, переданные словари состояния боя и commands.


static func add_stats(unit: CardInstance, atk_delta: int, hp_delta: int) -> void:
	if unit == null:
		return
	unit.current_attack += atk_delta
	unit.current_health += hp_delta
	unit.max_health += hp_delta


static func _has_prop(unit: CardInstance, prop_name: String) -> bool:
	return unit != null and unit.has_tag(prop_name)


static func _get_prop_value(unit: CardInstance, prop_name: String, default_val: int = 1) -> int:
	if unit == null:
		return 0
	return unit.get_tag_value(prop_name, default_val)


static func _is_dormant(unit: CardInstance) -> bool:
	return unit != null and unit.is_dormant()


static func _find_weakest_active_unit(board: Array[CardInstance], skip_slot: int) -> CardInstance:
	var weakest: CardInstance = null
	for idx in range(board.size()):
		if idx == skip_slot:
			continue
		var candidate: CardInstance = board[idx]
		if candidate != null and candidate.current_health > 0 and not _is_dormant(candidate):
			if weakest == null or candidate.current_health < weakest.current_health:
				weakest = candidate
	return weakest


static func process_corrupt_in_hand(state: BattleState, commands: Array[VisualCommand], for_player: bool, played_mana_cost: int) -> void:
	var hand: Array[CardInstance] = state.player_hand if for_player else state.enemy_hand
	for c: CardInstance in hand:
		if c == null or c.is_corrupted:
			continue
		if _has_prop(c, "corrupt") and played_mana_cost > c.current_mana_cost:
			c.is_corrupted = true
			var bonus: int = maxi(2, _get_prop_value(c, "corrupt", 2))
			add_stats(c, bonus, bonus)
			commands.append(VisualCommand.make(VisualCommand.Type.CARD_CORRUPTED, for_player, c.instance_id, -1, -1, bonus, "corrupt"))


static func trigger_on_play(state: BattleState, commands: Array[VisualCommand], unit: CardInstance, for_player: bool, slot_index: int, was_combo: bool, locked_mana: Dictionary, next_turn_bonus_mana: Dictionary) -> void:
	if unit == null:
		return
	var my_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board
	var opp_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	var rem_mana: int = state.player_mana if for_player else state.enemy_mana
	var max_mana: int = state.player_max_mana if for_player else state.enemy_max_mana

	## 1. Combo (Серия приёмов)
	if was_combo and _has_prop(unit, "combo"):
		var combo_val: int = maxi(1, _get_prop_value(unit, "combo", 1))
		add_stats(unit, combo_val, combo_val)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, combo_val, "combo"))

	## 2. Finale (Финал — вся мана потрачена до 0)
	if rem_mana == 0 and _has_prop(unit, "finale"):
		var fin_val: int = maxi(2, _get_prop_value(unit, "finale", 2))
		add_stats(unit, fin_val, fin_val)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, fin_val, "finale"))

	## 3. Manathirst (Жажда маны X)
	if _has_prop(unit, "manathirst"):
		var req_mana: int = maxi(1, _get_prop_value(unit, "manathirst", 4))
		if max_mana >= req_mana:
			add_stats(unit, 2, 2)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, req_mana, "manathirst"))

	## 4. Overload (Перегрузка)
	if _has_prop(unit, "overload"):
		var lock_amt: int = maxi(1, _get_prop_value(unit, "overload", 1))
		var total_locked: int = int(locked_mana.get(for_player, 0)) + lock_amt
		locked_mana[for_player] = total_locked
		if for_player:
			state.player_locked_mana = total_locked
		else:
			state.enemy_locked_mana = total_locked
		commands.append(VisualCommand.make(VisualCommand.Type.MANA_LOCKED_CHANGED, for_player, unit.instance_id, -1, slot_index, total_locked, "overload"))

	## 5. Invest / Future Mana (Инвестиция — переносит неиспользованную ману до лимита тега)
	if _has_prop(unit, "invest") or _has_prop(unit, "future_mana"):
		var inv_cap: int = maxi(1, _get_prop_value(unit, "invest", _get_prop_value(unit, "future_mana", 1)))
		if rem_mana > 0:
			var carried: int = mini(rem_mana, inv_cap)
			next_turn_bonus_mana[for_player] = int(next_turn_bonus_mana.get(for_player, 0)) + carried
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, carried, "invest"))

	## 6. Adj_buff (Усиление соседей — ключ TraitRegistry: "adj_buff")
	if _has_prop(unit, "adj_buff"):
		var buff_val: int = maxi(1, _get_prop_value(unit, "adj_buff", 1))
		var buffed_any: bool = false
		var offsets: Array[int] = [-1, 1]
		for offset: int in offsets:
			var adj_idx: int = slot_index + offset
			if adj_idx >= 0 and adj_idx < my_board.size():
				var ally: CardInstance = my_board[adj_idx]
				if ally != null and ally.current_health > 0 and not _is_dormant(ally):
					add_stats(ally, buff_val, buff_val)
					buffed_any = true
		if buffed_any:
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, buff_val, "adj_buff"))

	## 7. Devour (Пожирание врага с наименьшим ХП — ключ TraitRegistry: "devour")
	if _has_prop(unit, "devour"):
		var weakest_enemy: CardInstance = _find_weakest_active_unit(opp_board, -1)
		if weakest_enemy != null:
			var gain_atk: int = maxi(0, weakest_enemy.current_attack)
			var gain_hp: int = maxi(1, weakest_enemy.current_health)
			weakest_enemy.current_health = 0
			add_stats(unit, gain_atk, gain_hp)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, weakest_enemy.instance_id, slot_index, gain_hp, "devour"))

	## 8. Sacrifice (Жертвоприношение союзника с наименьшим ХП — ключ TraitRegistry: "sacrifice")
	if _has_prop(unit, "sacrifice"):
		var sac_bonus: int = maxi(1, _get_prop_value(unit, "sacrifice", 2))
		var weakest_ally: CardInstance = _find_weakest_active_unit(my_board, slot_index)
		if weakest_ally != null:
			var sac_atk: int = maxi(0, weakest_ally.current_attack) + sac_bonus
			var sac_hp: int = maxi(0, weakest_ally.current_health) + sac_bonus
			weakest_ally.current_health = 0
			add_stats(unit, sac_atk, sac_hp)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, weakest_ally.instance_id, slot_index, sac_bonus, "sacrifice"))

	## 9. Lucifer Pride (Гордыня Люцифера — ключ TraitRegistry: "lucifer_pride")
	if _has_prop(unit, "lucifer_pride"):
		var pride_atk: int = 0
		var pride_hp: int = 0
		for idx in range(my_board.size()):
			if idx == slot_index:
				continue
			var ally: CardInstance = my_board[idx]
			if ally != null and ally.current_health > 0 and not _is_dormant(ally):
				pride_atk += maxi(0, ally.current_attack)
				pride_hp += maxi(0, ally.current_health)
				ally.current_health = 0
		if pride_atk > 0 or pride_hp > 0:
			add_stats(unit, pride_atk, pride_hp)
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, pride_atk, "lucifer_pride"))

	## 10. Stat Swap (Обмен собственных атаки и здоровья)
	if _has_prop(unit, "stat_swap"):
		var old_atk: int = unit.current_attack
		unit.current_attack = maxi(0, unit.current_health)
		unit.current_health = maxi(1, old_atk)
		unit.max_health = maxi(unit.max_health, unit.current_health)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, for_player, unit.instance_id, -1, slot_index, 0, "stat_swap"))


static func check_kill_triggers_from_damage(state: BattleState, commands: Array[VisualCommand], killer: CardInstance, victim: CardInstance, pre_hp: int, actual_dmg: int, killer_is_player: bool) -> void:
	if killer == null or victim == null or victim.current_health > 0:
		return
	var excess: int = actual_dmg - maxi(0, pre_hp)
	if excess > 0 and killer.has_overkill():
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, killer_is_player, killer.instance_id, -1, -1, excess, "overkill"))
		damage_hero(state, commands, not killer_is_player, excess)
	elif excess == 0 and killer.has_honorable_kill():
		killer.spell_cooldown_left = 0
		if killer_is_player:
			state.player_mana = mini(state.player_mana + 1, state.config.max_mana_cap)
		else:
			state.enemy_mana = mini(state.enemy_mana + 1, state.config.max_mana_cap)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, killer_is_player, killer.instance_id, -1, -1, 1, "honorable_kill"))
		commands.append(VisualCommand.make(VisualCommand.Type.MANA_CHANGED, killer_is_player, -1, -1, -1, state.player_mana if killer_is_player else state.enemy_mana))


static func deal_damage_to_unit(state: BattleState, commands: Array[VisualCommand], _source: CardInstance, target: CardInstance, amount: int, attacker_is_player: bool, emit_damage_cmd: bool) -> int:
	if target == null or amount <= 0 or _is_dormant(target):
		return 0
	var target_is_player: bool = state.player_board.has(target)
	var actual: int = target.take_damage(amount)
	if actual == 0:
		commands.append(VisualCommand.make(VisualCommand.Type.SHIELD_BROKEN, target_is_player, -1, target.instance_id))
		return 0
	if emit_damage_cmd:
		commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, attacker_is_player, -1, target.instance_id, -1, actual))
	if target.current_health > 0:
		trigger_on_damage_survived(commands, target, target_is_player)
	return actual


static func trigger_on_damage_survived(commands: Array[VisualCommand], unit: CardInstance, owner_is_player: bool) -> void:
	if unit == null or unit.current_health <= 0:
		return
	if unit.has_frenzy() and not unit.frenzy_triggered:
		unit.frenzy_triggered = true
		var frenzy_bonus: int = maxi(2, _get_prop_value(unit, "frenzy", 2))
		unit.current_attack += frenzy_bonus
		unit.spell_cooldown_left = 0
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, frenzy_bonus, "frenzy"))
	if _has_prop(unit, "enrage"):
		var enrage_bonus: int = maxi(1, _get_prop_value(unit, "enrage", 1))
		unit.current_attack += enrage_bonus
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, enrage_bonus, "enrage"))


static func heal_unit(commands: Array[VisualCommand], unit: CardInstance, amount: int, owner_is_player: bool) -> void:
	if unit == null or unit.current_health <= 0 or _is_dormant(unit):
		return
	var missing: int = maxi(0, unit.max_health - unit.current_health)
	var actual_heal: int = mini(maxi(0, amount), missing)
	var overflow: int = maxi(0, amount - missing)
	if actual_heal > 0:
		unit.current_health += actual_heal
		commands.append(VisualCommand.make(VisualCommand.Type.HEAL_APPLIED, owner_is_player, -1, unit.instance_id, -1, actual_heal))
	if overflow > 0 and unit.has_overheal():
		var oh_bonus: int = maxi(1, _get_prop_value(unit, "overheal", 1))
		add_stats(unit, oh_bonus, oh_bonus)
		commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, oh_bonus, "overheal"))


static func on_friendly_unit_died(state: BattleState, commands: Array[VisualCommand], dead_unit: CardInstance, owner_is_player: bool, friendly_deaths_total: Dictionary) -> void:
	friendly_deaths_total[owner_is_player] = int(friendly_deaths_total.get(owner_is_player, 0)) + 1

	## Насыщение (Infuse) карт в руке владельца (+3/+3)
	var hand: Array[CardInstance] = state.player_hand if owner_is_player else state.enemy_hand
	for c: CardInstance in hand:
		if c == null or c.is_infused:
			continue
		if _has_prop(c, "infuse"):
			var req: int = maxi(1, _get_prop_value(c, "infuse", 2))
			c.infuse_progress += 1
			if c.infuse_progress >= req:
				c.is_infused = true
				add_stats(c, 3, 3)
				commands.append(VisualCommand.make(VisualCommand.Type.CARD_INFUSED, owner_is_player, c.instance_id, -1, -1, c.infuse_progress, "infused"))
			else:
				commands.append(VisualCommand.make(VisualCommand.Type.CARD_INFUSED, owner_is_player, c.instance_id, -1, -1, c.infuse_progress, "infuse"))

	## Пассивный рост Гордыни Люцифера на столе при гибели союзника
	var board: Array[CardInstance] = state.player_board if owner_is_player else state.enemy_board
	for ally: CardInstance in board:
		if ally != null and ally != dead_unit and ally.current_health > 0 and not _is_dormant(ally):
			if _has_prop(ally, "lucifer_pride"):
				add_stats(ally, 1, 1)
				commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, ally.instance_id, -1, -1, 1, "lucifer_pride"))


static func trigger_deathrattle(state: BattleState, commands: Array[VisualCommand], unit: CardInstance, owner_is_player: bool, draw_card_cb: Callable) -> void:
	if unit == null:
		return
	if _has_prop(unit, "deathrattle_draw"):
		var draw_cnt: int = maxi(1, _get_prop_value(unit, "deathrattle_draw", 1))
		commands.append(VisualCommand.make(VisualCommand.Type.DEATHRATTLE_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, draw_cnt, "deathrattle_draw"))
		for _i in range(draw_cnt):
			if draw_card_cb.is_valid():
				draw_card_cb.call(owner_is_player)

	## Предсмертный бафф стола (ключ TraitRegistry: "death_buff")
	if _has_prop(unit, "death_buff"):
		var buff_val: int = maxi(1, _get_prop_value(unit, "death_buff", 1))
		var board: Array[CardInstance] = state.player_board if owner_is_player else state.enemy_board
		var buffed_any: bool = false
		for ally: CardInstance in board:
			if ally != null and ally.current_health > 0 and not _is_dormant(ally):
				add_stats(ally, buff_val, buff_val)
				buffed_any = true
		if buffed_any:
			commands.append(VisualCommand.make(VisualCommand.Type.ABILITY_TRIGGERED, owner_is_player, unit.instance_id, -1, -1, buff_val, "death_buff"))


static func damage_hero(state: BattleState, commands: Array[VisualCommand], target_is_player: bool, amount: int) -> int:
	if amount <= 0:
		return 0
	var remaining: int = amount
	var reduction: int = maxi(0, state.player_damage_reduction if target_is_player else state.enemy_damage_reduction)
	if reduction > 0:
		remaining = maxi(0, remaining - reduction)
	if remaining <= 0:
		return 0
	var armor: int = maxi(0, state.player_armor if target_is_player else state.enemy_armor)
	var absorbed_by_armor: int = mini(armor, remaining)
	if absorbed_by_armor > 0:
		if target_is_player:
			state.player_armor = armor - absorbed_by_armor
		else:
			state.enemy_armor = armor - absorbed_by_armor
		remaining -= absorbed_by_armor
	if remaining <= 0:
		commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, not target_is_player, -1, -1, -1, 0, "armor"))
		return 0
	if target_is_player:
		state.player_hp -= remaining
	else:
		state.enemy_hp -= remaining
	commands.append(VisualCommand.make(VisualCommand.Type.DAMAGE_DEALT, not target_is_player, -1, -1, -1, remaining))
	return remaining


static func heal_hero(state: BattleState, commands: Array[VisualCommand], for_player: bool, amount: int) -> void:
	if amount <= 0:
		return
	if for_player:
		state.player_hp = mini(state.player_hp + amount, state.config.player_start_hp)
	else:
		state.enemy_hp = mini(state.enemy_hp + amount, state.enemy_max_hp)
	commands.append(VisualCommand.make(VisualCommand.Type.HEAL_APPLIED, for_player, -1, -1, -1, amount))
