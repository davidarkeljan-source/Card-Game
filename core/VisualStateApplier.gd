class_name VisualStateApplier
extends RefCounted

## Чистый статический модуль применения VisualCommand к визуальной копии BattleState.
## Не содержит правил боя, Node, Tween и await; опирается только на явные дельты и оверрайды.


static func apply_command_to_state(v_state: BattleState, cmd: VisualCommand) -> void:
	if v_state == null or cmd == null:
		return
	match cmd.type:
		VisualCommand.Type.TURN_STARTED:
			_apply_turn_started(v_state, cmd)

		VisualCommand.Type.MANA_CHANGED, VisualCommand.Type.MANA_LOCKED_CHANGED:
			_apply_mana_deltas(v_state, cmd.is_player, cmd)

		VisualCommand.Type.DECK_RESHUFFLED:
			var r_deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			var r_discard: Array[CardDefinition] = v_state.player_discard if cmd.is_player else v_state.enemy_discard
			if not r_discard.is_empty():
				r_deck.append_array(r_discard)
				r_discard.clear()

		VisualCommand.Type.CARD_BURNED:
			var b_deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			var b_discard: Array[CardDefinition] = v_state.player_discard if cmd.is_player else v_state.enemy_discard
			var burned_def: CardDefinition = _pop_deck_def(b_deck, cmd.tag)
			if burned_def == null and cmd.tag != "":
				burned_def = GameData.get_creature(cmd.tag)
			if burned_def != null:
				b_discard.append(burned_def)

		VisualCommand.Type.CARD_DRAWN:
			var d_deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			var d_hand: Array[CardInstance] = v_state.player_hand if cmd.is_player else v_state.enemy_hand
			var drawn_def: CardDefinition = _pop_deck_def(d_deck, cmd.tag)
			if drawn_def == null and cmd.tag != "":
				drawn_def = GameData.get_creature(cmd.tag)
			if drawn_def != null:
				var sp_def: SpellDefinition = _resolve_spell_for_card(drawn_def, cmd.spell_id)
				d_hand.append(CardInstance.create_creature(cmd.source_id, drawn_def, cmd.is_player, sp_def))
				_sync_next_instance_id(v_state, cmd.source_id)

		VisualCommand.Type.CURSE_ADDED:
			_apply_curse_added(v_state, cmd)

		VisualCommand.Type.TRAP_TRIGGERED:
			var t_deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			_pop_deck_def(t_deck, cmd.tag)

		VisualCommand.Type.CARD_CORRUPTED:
			var c_card: CardInstance = _find_hand_card_by_id(v_state, cmd.source_id)
			if c_card != null:
				c_card.is_corrupted = true
				_apply_unit_deltas(c_card, cmd)

		VisualCommand.Type.CARD_INFUSED:
			var i_card: CardInstance = _find_hand_card_by_id(v_state, cmd.source_id)
			if i_card != null:
				i_card.infuse_progress = cmd.value
				if cmd.tag == "infused":
					i_card.is_infused = true
				_apply_unit_deltas(i_card, cmd)

		VisualCommand.Type.CREATURE_SUMMONED:
			_apply_creature_summoned(v_state, cmd)

		VisualCommand.Type.SPELL_GRANTED:
			var g_unit: CardInstance = v_state.find_unit_by_id(cmd.target_id if cmd.target_id >= 0 else cmd.source_id)
			if g_unit != null:
				var granted_id: String = cmd.spell_id if cmd.spell_id != "" else cmd.tag
				if granted_id != "":
					g_unit.bound_spell = _duplicate_spell(granted_id)
				_apply_status_overrides(g_unit, cmd)

		VisualCommand.Type.SPELL_UNLOCKED:
			var ul_unit: CardInstance = v_state.find_unit_by_id(cmd.target_id if cmd.target_id >= 0 else cmd.source_id)
			if ul_unit != null:
				_apply_status_overrides(ul_unit, cmd)

		VisualCommand.Type.SPELL_CAST:
			_apply_spell_cast(v_state, cmd)

		VisualCommand.Type.SPELL_FIZZLED:
			pass

		VisualCommand.Type.ATTACK_EXECUTED:
			var atk_u: CardInstance = v_state.find_unit_by_id(cmd.source_id)
			if atk_u != null:
				_apply_status_overrides(atk_u, cmd)

		VisualCommand.Type.DAMAGE_DEALT:
			if cmd.target_id < 0:
				_apply_hero_deltas(v_state, not cmd.is_player, cmd)
			else:
				var dmg_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
				if dmg_u != null:
					_apply_unit_deltas(dmg_u, cmd)

		VisualCommand.Type.SHIELD_BROKEN:
			var sh_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
			if sh_u != null:
				sh_u.has_divine_shield = false

		VisualCommand.Type.STEALTH_BROKEN:
			var st_id: int = cmd.source_id if cmd.source_id >= 0 else cmd.target_id
			var st_u: CardInstance = v_state.find_unit_by_id(st_id)
			if st_u != null:
				st_u.has_stealth = false

		VisualCommand.Type.HEAL_APPLIED:
			if cmd.target_id >= 0:
				var heal_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
				if heal_u != null:
					_apply_unit_deltas(heal_u, cmd)
			else:
				_apply_hero_deltas(v_state, cmd.is_player, cmd)

		VisualCommand.Type.UNIT_DIED:
			var dead_board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			var dead_discard: Array[CardDefinition] = v_state.player_discard if cmd.is_player else v_state.enemy_discard
			if cmd.slot_index >= 0 and cmd.slot_index < dead_board.size():
				var dead_u: CardInstance = dead_board[cmd.slot_index]
				if dead_u != null and (cmd.source_id < 0 or dead_u.instance_id == cmd.source_id):
					if dead_u.creature_def != null:
						dead_discard.append(dead_u.creature_def)
					dead_board[cmd.slot_index] = null

		VisualCommand.Type.UNIT_REBORN:
			var rb_u: CardInstance = v_state.find_unit_by_id(cmd.source_id)
			if rb_u == null:
				var rb_board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
				if cmd.slot_index >= 0 and cmd.slot_index < rb_board.size():
					rb_u = rb_board[cmd.slot_index]
			if rb_u != null:
				rb_u.reset_for_rebirth()
				_apply_status_overrides(rb_u, cmd)

		VisualCommand.Type.DEATHRATTLE_TRIGGERED:
			pass

		VisualCommand.Type.ABILITY_TRIGGERED:
			_apply_ability_triggered(v_state, cmd)

		VisualCommand.Type.ENV_PROGRESS:
			var prep_p: ZoneEffect = v_state.player_prepared_env if cmd.is_player else v_state.enemy_prepared_env
			if prep_p != null:
				prep_p.current_progress = cmd.env_progress_override if cmd.env_progress_override >= 0 else cmd.value

		VisualCommand.Type.ENV_ACTIVATED:
			_apply_env_activated(v_state, cmd)

		VisualCommand.Type.ENV_TICKED:
			_apply_env_ticked(v_state, cmd)

		VisualCommand.Type.ENV_EXPIRED, VisualCommand.Type.ENV_HALF_CLEANSED:
			if cmd.is_player:
				v_state.player_half_env = null
			else:
				v_state.enemy_half_env = null

		VisualCommand.Type.GAME_OVER:
			v_state.game_over = true
			v_state.player_won = cmd.is_player


static func _apply_turn_started(v_state: BattleState, cmd: VisualCommand) -> void:
	v_state.is_player_turn = cmd.is_player
	if cmd.is_player:
		v_state.player_turns_taken += 1
	else:
		v_state.enemy_turns_taken += 1
	v_state.turn_number = cmd.value if cmd.value > 0 else maxi(v_state.player_turns_taken, v_state.enemy_turns_taken)
	v_state.cards_played_this_turn = 0
	v_state.spells_cast_this_turn = 0
	_apply_mana_deltas(v_state, cmd.is_player, cmd)

	var opp_board: Array[CardInstance] = v_state.enemy_board if cmd.is_player else v_state.player_board
	for opp_u: CardInstance in opp_board:
		if opp_u != null and opp_u.stun_turns_left > 0:
			opp_u.stun_turns_left -= 1

	var own_board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
	for own_u: CardInstance in own_board:
		if own_u == null:
			continue
		own_u.turns_on_board += 1
		if own_u.dormant_turns_left > 0:
			own_u.dormant_turns_left -= 1
			if own_u.dormant_turns_left > 0:
				own_u.actions_left = 0
				continue
		if own_u.fire_mage_spent:
			own_u.actions_left = 0
		else:
			own_u.actions_left = 0 if own_u.is_stunned else own_u.get_max_actions_per_turn()
		if own_u.spell_cooldown_left > 0:
			own_u.spell_cooldown_left -= 1


static func _apply_curse_added(v_state: BattleState, cmd: VisualCommand) -> void:
	var hand: Array[CardInstance] = v_state.player_hand if cmd.is_player else v_state.enemy_hand
	var dmg: int = maxi(1, cmd.value)
	var curse_def := CardDefinition.new()
	curse_def.id = cmd.tag if cmd.tag != "" else "abyssal_curse"
	curse_def.name_key = "CARD_ABYSSAL_CURSE"
	curse_def.desc_key = "CARD_ABYSSAL_CURSE_DESC"
	curse_def.mana_cost = 2
	curse_def.attack = 0
	curse_def.health = 1
	curse_def.tags = ["abyssal_curse_%d" % dmg]
	var curse_inst: CardInstance = CardInstance.create_creature(cmd.source_id, curse_def, cmd.is_player, null)
	curse_inst.is_curse = true
	hand.append(curse_inst)
	_sync_next_instance_id(v_state, cmd.source_id)


static func _apply_creature_summoned(v_state: BattleState, cmd: VisualCommand) -> void:
	var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
	if cmd.slot_index < 0 or cmd.slot_index >= board.size():
		push_warning("VisualStateApplier.CREATURE_SUMMONED: invalid slot_index %d" % cmd.slot_index)
		return
	var summoned: CardInstance = _remove_hand_card_by_id(v_state, cmd.source_id, cmd.is_player)
	if summoned == null:
		push_warning("VisualStateApplier.CREATURE_SUMMONED: instance_id=%d not found in hand" % cmd.source_id)
		return
	v_state.cards_played_this_turn += 1
	summoned.turns_on_board = 0
	summoned.spell_cooldown_left = 0
	if cmd.spell_id != "":
		if summoned.bound_spell == null or summoned.bound_spell.id != cmd.spell_id:
			summoned.bound_spell = _duplicate_spell(cmd.spell_id)
	elif summoned.bound_spell == null and summoned.creature_def != null and summoned.creature_def.default_spell_id != "":
		summoned.bound_spell = _duplicate_spell(summoned.creature_def.default_spell_id)
	_apply_status_overrides(summoned, cmd)
	if cmd.actions_left_override < 0:
		if summoned.is_dormant():
			summoned.actions_left = 0
		elif summoned.has_charge() or summoned.has_rush():
			summoned.actions_left = summoned.get_max_actions_per_turn()
		else:
			summoned.actions_left = 0
	board[cmd.slot_index] = summoned


static func _apply_spell_cast(v_state: BattleState, cmd: VisualCommand) -> void:
	v_state.spells_cast_this_turn += 1
	var caster: CardInstance = v_state.find_unit_by_id(cmd.source_id)
	if caster != null and cmd.cooldown_override >= 0:
		caster.spell_cooldown_left = cmd.cooldown_override
	if not cmd.affected_ids.is_empty():
		for uid: int in cmd.affected_ids:
			var aoe_u: CardInstance = v_state.find_unit_by_id(uid)
			if aoe_u != null:
				_apply_unit_deltas(aoe_u, cmd)
				_apply_control_overrides(aoe_u, cmd)
	elif cmd.target_id >= 0:
		var tgt_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
		if tgt_u != null:
			_apply_unit_deltas(tgt_u, cmd)
			_apply_control_overrides(tgt_u, cmd)


static func _apply_ability_triggered(v_state: BattleState, cmd: VisualCommand) -> void:
	if cmd.tag == "absorb" or cmd.tag == "magnetic":
		v_state.cards_played_this_turn += 1
		var target_u: CardInstance = v_state.find_unit_by_id(cmd.source_id)
		var merged_card: CardInstance = _remove_hand_card_by_id(v_state, cmd.target_id, cmd.is_player)
		if target_u != null:
			_apply_unit_deltas(target_u, cmd)
			_apply_status_overrides(target_u, cmd)
			if merged_card != null:
				target_u.merge_tags_from(merged_card.active_tags)
		return
	if cmd.tag == "adj_buff" or cmd.tag == "death_buff":
		for uid: int in cmd.affected_ids:
			var aoe_u: CardInstance = v_state.find_unit_by_id(uid)
			if aoe_u != null:
				_apply_unit_deltas(aoe_u, cmd)
				_apply_status_overrides(aoe_u, cmd)
		return
	if cmd.tag == "overkill" or cmd.tag == "invest" or cmd.tag == "future_mana" or cmd.tag == "abyssal_curse":
		return
	if cmd.tag == "devour" or cmd.tag == "sacrifice" or cmd.tag == "lucifer_pride":
		for victim_id: int in cmd.affected_ids:
			var victim_u: CardInstance = v_state.find_unit_by_id(victim_id)
			if victim_u != null:
				victim_u.current_health = 0
	var src_u: CardInstance = v_state.find_unit_by_id(cmd.source_id)
	if src_u != null:
		if cmd.tag == "fire_mage_charge":
			src_u.fire_mage_charging = false
			src_u.fire_mage_spent = true
		elif cmd.tag == "frenzy":
			src_u.frenzy_triggered = true
		elif cmd.tag == "dormant":
			src_u.dormant_turns_left = 0
		_apply_unit_deltas(src_u, cmd)
		_apply_status_overrides(src_u, cmd)


static func _apply_env_activated(v_state: BattleState, cmd: VisualCommand) -> void:
	var prep_act: ZoneEffect = v_state.player_prepared_env if cmd.is_player else v_state.enemy_prepared_env
	var env_copy: ZoneEffect = null
	if prep_act != null and (cmd.tag == "" or prep_act.id == cmd.tag):
		prep_act.current_progress = cmd.env_progress_override if cmd.env_progress_override >= 0 else 0
		env_copy = prep_act.clone_runtime()
	elif cmd.tag != "":
		var env_def: ZoneEffect = GameData.get_environment(cmd.tag)
		if env_def != null:
			env_copy = env_def.clone_runtime()
	if env_copy == null:
		return
	env_copy.owner_is_player = cmd.is_player
	env_copy.remaining_turns = cmd.env_remaining_override if cmd.env_remaining_override >= 0 else maxi(1, cmd.value)
	var mode: int = cmd.env_replace_mode_override if cmd.env_replace_mode_override >= 0 else int(env_copy.replace_mode)
	if mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY:
		if cmd.is_player:
			v_state.player_half_env = env_copy
		else:
			v_state.enemy_half_env = env_copy
	else:
		v_state.player_half_env = env_copy.clone_runtime()
		v_state.enemy_half_env = env_copy.clone_runtime()


static func _apply_env_ticked(v_state: BattleState, cmd: VisualCommand) -> void:
	if cmd.env_remaining_override >= 0:
		var half_env: ZoneEffect = v_state.player_half_env if cmd.is_player else v_state.enemy_half_env
		if half_env != null and (cmd.tag == "" or half_env.id == cmd.tag):
			half_env.remaining_turns = cmd.env_remaining_override
	if cmd.has_unit_stat_delta():
		for uid: int in cmd.affected_ids:
			var env_u: CardInstance = v_state.find_unit_by_id(uid)
			if env_u != null:
				_apply_unit_deltas(env_u, cmd)


static func _apply_unit_deltas(u: CardInstance, cmd: VisualCommand) -> void:
	if u == null:
		return
	if cmd.max_hp_delta != 0:
		u.max_health = maxi(1, u.max_health + cmd.max_hp_delta)
	if cmd.atk_delta != 0:
		u.current_attack = maxi(0, u.current_attack + cmd.atk_delta)
	if cmd.hp_delta != 0:
		u.current_health += cmd.hp_delta


static func _apply_hero_deltas(v_state: BattleState, target_is_player: bool, cmd: VisualCommand) -> void:
	if target_is_player:
		v_state.player_hp += cmd.hp_delta
		if cmd.armor_delta != 0:
			v_state.player_armor = maxi(0, v_state.player_armor + cmd.armor_delta)
	else:
		v_state.enemy_hp += cmd.hp_delta
		if cmd.armor_delta != 0:
			v_state.enemy_armor = maxi(0, v_state.enemy_armor + cmd.armor_delta)


static func _apply_mana_deltas(v_state: BattleState, is_player: bool, cmd: VisualCommand) -> void:
	var max_cap: int = v_state.config.max_mana_cap if v_state.config != null else 10
	if is_player:
		if cmd.max_mana_delta != 0:
			v_state.player_max_mana = clampi(v_state.player_max_mana + cmd.max_mana_delta, 0, max_cap)
		if cmd.mana_delta != 0:
			v_state.player_mana = clampi(v_state.player_mana + cmd.mana_delta, 0, max_cap)
		if cmd.locked_mana_delta != 0:
			v_state.player_locked_mana = maxi(0, v_state.player_locked_mana + cmd.locked_mana_delta)
	else:
		if cmd.max_mana_delta != 0:
			v_state.enemy_max_mana = clampi(v_state.enemy_max_mana + cmd.max_mana_delta, 0, max_cap)
		if cmd.mana_delta != 0:
			v_state.enemy_mana = clampi(v_state.enemy_mana + cmd.mana_delta, 0, max_cap)
		if cmd.locked_mana_delta != 0:
			v_state.enemy_locked_mana = maxi(0, v_state.enemy_locked_mana + cmd.locked_mana_delta)


static func _apply_status_overrides(u: CardInstance, cmd: VisualCommand) -> void:
	if u == null:
		return
	if cmd.cooldown_override >= 0:
		u.spell_cooldown_left = cmd.cooldown_override
	_apply_control_overrides(u, cmd)


static func _apply_control_overrides(u: CardInstance, cmd: VisualCommand) -> void:
	if u == null:
		return
	if cmd.stun_turns_override >= 0:
		u.stun_turns_left = cmd.stun_turns_override
	if cmd.actions_left_override >= 0:
		u.actions_left = cmd.actions_left_override
	if cmd.dormant_turns_override >= 0:
		u.dormant_turns_left = cmd.dormant_turns_override


static func _duplicate_spell(spell_id: String) -> SpellDefinition:
	if spell_id == "":
		return null
	var base_sp: SpellDefinition = GameData.get_spell(spell_id)
	return base_sp.duplicate() if base_sp != null else null


static func _resolve_spell_for_card(def: CardDefinition, cmd_spell_id: String) -> SpellDefinition:
	if cmd_spell_id != "":
		return GameData.get_spell(cmd_spell_id)
	if def != null and def.default_spell_id != "":
		return GameData.get_spell(def.default_spell_id)
	return null


static func _pop_deck_def(deck: Array[CardDefinition], def_id: String) -> CardDefinition:
	for i in range(deck.size() - 1, -1, -1):
		var def: CardDefinition = deck[i]
		if def != null and (def_id == "" or def.id == def_id):
			deck.remove_at(i)
			return def
	return null


static func _find_hand_card_by_id(v_state: BattleState, card_id: int) -> CardInstance:
	if card_id < 0:
		return null
	for c: CardInstance in v_state.player_hand:
		if c != null and c.instance_id == card_id:
			return c
	for c: CardInstance in v_state.enemy_hand:
		if c != null and c.instance_id == card_id:
			return c
	return null


static func _remove_hand_card_by_id(v_state: BattleState, card_id: int, is_player: bool) -> CardInstance:
	var hand: Array[CardInstance] = v_state.player_hand if is_player else v_state.enemy_hand
	for i in range(hand.size()):
		var c: CardInstance = hand[i]
		if c != null and c.instance_id == card_id:
			hand.remove_at(i)
			return c
	return null


static func _sync_next_instance_id(v_state: BattleState, used_id: int) -> void:
	if used_id >= 0:
		v_state.next_instance_id = maxi(v_state.next_instance_id, used_id + 1)
