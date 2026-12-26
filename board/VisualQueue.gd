class_name VisualQueue
extends Node

signal queue_finished

var is_playing: bool = false
var step_delay: float = 0.34
var board_view: BoardView = null
var boss_view: BossView = null


func play_commands(commands: Array[VisualCommand], pre_state: BattleState, final_state: BattleState) -> void:
	if commands.is_empty():
		if board_view != null:
			board_view.display_state = null
		_sync_views(final_state)
		queue_finished.emit()
		return

	is_playing = true
	var visual_state: BattleState = pre_state.clone() if pre_state != null else final_state.clone()
	if board_view != null:
		board_view.display_state = visual_state
	_sync_views(visual_state)

	for cmd in commands:
		if not is_inside_tree():
			break
		var log_text: String = _format_command(cmd, visual_state)
		if log_text != "":
			EventBus.battle_log_message.emit(log_text)

		await _apply_and_animate(cmd, visual_state)

	is_playing = false
	if board_view != null:
		board_view.display_state = null
	BossMoodEvaluator.evaluate(final_state)
	_sync_views(final_state)
	queue_finished.emit()


func _sync_views(state: BattleState) -> void:
	if board_view != null:
		board_view.refresh_all()
	if boss_view != null:
		boss_view.refresh_stats(state)


func _build_visual_spell(def: CardDefinition) -> SpellDefinition:
	if def == null or def.default_spell_id == "":
		return null
	var base_sp: SpellDefinition = GameData.get_spell(def.default_spell_id)
	if base_sp == null:
		return null
	var sp_copy: SpellDefinition = base_sp.duplicate()
	sp_copy.spell_level = maxi(1, def.bound_spell_level)
	return sp_copy


func _build_visual_spell_from_cmd(def: CardDefinition, cmd: VisualCommand) -> SpellDefinition:
	if cmd != null and cmd.spell_id != "":
		var snap_sp: SpellDefinition = GameData.get_spell(cmd.spell_id)
		if snap_sp != null:
			var snap_copy: SpellDefinition = snap_sp.duplicate()
			snap_copy.spell_level = maxi(1, cmd.spell_level)
			return snap_copy
	return _build_visual_spell(def)


func _apply_unit_deltas(u: CardInstance, cmd: VisualCommand) -> void:
	if u == null or not cmd.has_explicit_deltas:
		return
	u.current_attack += cmd.atk_delta
	u.current_health += cmd.hp_delta
	u.max_health += cmd.max_hp_delta


func _apply_hero_deltas(v_state: BattleState, target_is_player: bool, cmd: VisualCommand) -> void:
	if v_state == null or not cmd.has_explicit_deltas:
		return
	if target_is_player:
		v_state.player_armor = maxi(0, v_state.player_armor + cmd.armor_delta)
		v_state.player_hp += cmd.hp_delta
	else:
		v_state.enemy_armor = maxi(0, v_state.enemy_armor + cmd.armor_delta)
		v_state.enemy_hp += cmd.hp_delta


func _apply_mana_deltas(v_state: BattleState, is_player: bool, cmd: VisualCommand) -> void:
	if v_state == null or not cmd.has_explicit_deltas:
		return
	var max_cap: int = v_state.config.max_mana_cap if v_state.config != null else 10
	if is_player:
		if cmd.max_mana_delta != 0:
			v_state.player_max_mana = clampi(v_state.player_max_mana + cmd.max_mana_delta, 0, max_cap)
		if cmd.locked_mana_delta != 0:
			v_state.player_locked_mana = maxi(0, v_state.player_locked_mana + cmd.locked_mana_delta)
		if cmd.mana_delta != 0:
			v_state.player_mana = clampi(v_state.player_mana + cmd.mana_delta, 0, max_cap)
	else:
		if cmd.max_mana_delta != 0:
			v_state.enemy_max_mana = clampi(v_state.enemy_max_mana + cmd.max_mana_delta, 0, max_cap)
		if cmd.locked_mana_delta != 0:
			v_state.enemy_locked_mana = maxi(0, v_state.enemy_locked_mana + cmd.locked_mana_delta)
		if cmd.mana_delta != 0:
			v_state.enemy_mana = clampi(v_state.enemy_mana + cmd.mana_delta, 0, max_cap)


func _apply_status_overrides(u: CardInstance, cmd: VisualCommand) -> void:
	if u == null or not cmd.has_explicit_deltas:
		return
	if cmd.cooldown_override >= 0:
		u.spell_cooldown_left = cmd.cooldown_override
	if cmd.stun_turns_override >= 0:
		u.stun_turns_left = cmd.stun_turns_override
	if cmd.actions_left_override >= 0:
		u.actions_left = cmd.actions_left_override


func _pop_deck_def(deck: Array[CardDefinition], def_id: String) -> CardDefinition:
	if deck.is_empty():
		return null
	var top: CardDefinition = deck[deck.size() - 1]
	if def_id == "" or (top != null and top.id == def_id):
		return deck.pop_back()
	for i in range(deck.size() - 1, -1, -1):
		var candidate: CardDefinition = deck[i]
		if candidate != null and candidate.id == def_id:
			deck.remove_at(i)
			return candidate
	return null


func _remove_hand_card_by_id(v_state: BattleState, card_id: int, is_player: bool) -> CardInstance:
	if v_state == null or card_id < 0:
		return null
	var hand: Array[CardInstance] = v_state.player_hand if is_player else v_state.enemy_hand
	for i in range(hand.size()):
		if hand[i] != null and hand[i].instance_id == card_id:
			var removed: CardInstance = hand[i]
			hand.remove_at(i)
			return removed
	return null


func _apply_and_animate(cmd: VisualCommand, v_state: BattleState) -> void:
	match cmd.type:
		VisualCommand.Type.TURN_STARTED:
			v_state.is_player_turn = cmd.is_player
			v_state.cards_played_this_turn = 0
			v_state.spells_cast_this_turn = 0
			v_state.turn_number = cmd.value
			var max_cap: int = v_state.config.max_mana_cap if v_state.config != null else 10
			var start_mana: int = v_state.config.start_mana if v_state.config != null else 1
			if cmd.is_player:
				v_state.player_turns_taken += 1
				if cmd.has_explicit_deltas:
					_apply_mana_deltas(v_state, true, cmd)
				else:
					v_state.player_max_mana = mini(v_state.player_max_mana + 1, max_cap) if v_state.player_turns_taken > 1 else start_mana
					v_state.player_mana = v_state.player_max_mana
					v_state.player_locked_mana = 0
			else:
				v_state.enemy_turns_taken += 1
				if cmd.has_explicit_deltas:
					_apply_mana_deltas(v_state, false, cmd)
				else:
					v_state.enemy_max_mana = mini(v_state.enemy_max_mana + 1, max_cap) if v_state.enemy_turns_taken > 1 else start_mana
					v_state.enemy_mana = v_state.enemy_max_mana
					v_state.enemy_locked_mana = 0

			var ended_board: Array[CardInstance] = v_state.enemy_board if cmd.is_player else v_state.player_board
			for u in ended_board:
				if u != null and u.stun_turns_left > 0:
					u.stun_turns_left = maxi(0, u.stun_turns_left - 1)

			var turn_board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			for u in turn_board:
				if u != null:
					u.turns_on_board += 1
					if u.dormant_turns_left > 0:
						u.dormant_turns_left -= 1
						if u.dormant_turns_left > 0:
							u.actions_left = 0
							continue
					if u.fire_mage_spent:
						u.actions_left = 0
					else:
						u.actions_left = 0 if u.is_stunned else u.get_max_actions_per_turn()
					if u.spell_cooldown_left > 0:
						u.spell_cooldown_left -= 1
			_sync_views(v_state)
			await _wait_step(0.5)

		VisualCommand.Type.MANA_CHANGED:
			if cmd.has_explicit_deltas:
				_apply_mana_deltas(v_state, cmd.is_player, cmd)
			elif cmd.is_player:
				v_state.player_mana = maxi(0, cmd.value)
			else:
				v_state.enemy_mana = maxi(0, cmd.value)
			_sync_views(v_state)

		VisualCommand.Type.MANA_LOCKED_CHANGED:
			if cmd.has_explicit_deltas:
				_apply_mana_deltas(v_state, cmd.is_player, cmd)
			elif cmd.is_player:
				v_state.player_locked_mana = maxi(0, cmd.value)
			else:
				v_state.enemy_locked_mana = maxi(0, cmd.value)
			_sync_views(v_state)
			await _wait_step(0.3)

		VisualCommand.Type.DECK_RESHUFFLED:
			var r_deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			var r_discard: Array[CardDefinition] = v_state.player_discard if cmd.is_player else v_state.enemy_discard
			r_deck.append_array(r_discard)
			r_discard.clear()
			_sync_views(v_state)

		VisualCommand.Type.CARD_BURNED:
			var b_deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			var b_discard: Array[CardDefinition] = v_state.player_discard if cmd.is_player else v_state.enemy_discard
			var burned_def: CardDefinition = _pop_deck_def(b_deck, cmd.tag)
			if burned_def == null and cmd.tag != "":
				burned_def = GameData.get_creature(cmd.tag)
			if burned_def != null:
				b_discard.append(burned_def)
			_sync_views(v_state)
			await _wait_step(0.3)

		VisualCommand.Type.CARD_DRAWN:
			var deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			var hand: Array[CardInstance] = v_state.player_hand if cmd.is_player else v_state.enemy_hand
			var drawn_def: CardDefinition = _pop_deck_def(deck, cmd.tag)
			if drawn_def == null:
				drawn_def = GameData.get_creature(cmd.tag)
			if drawn_def != null:
				var sp: SpellDefinition = _build_visual_spell_from_cmd(drawn_def, cmd)
				hand.append(CardInstance.create_creature(cmd.source_id, drawn_def, cmd.is_player, sp))
			_sync_views(v_state)

		VisualCommand.Type.CURSE_ADDED:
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
			var c_inst := CardInstance.create_creature(cmd.source_id, curse_def, cmd.is_player, null)
			c_inst.is_curse = true
			hand.append(c_inst)
			_sync_views(v_state)
			await _wait_step(0.45)

		VisualCommand.Type.TRAP_TRIGGERED:
			var t_deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			_pop_deck_def(t_deck, cmd.tag)
			_sync_views(v_state)
			if board_view != null:
				var target_ctrl: Control = (board_view.top_hud_label as Control) if cmd.is_player else (board_view.enemy_hero_btn as Control)
				await _shake_control(target_ctrl)
			else:
				await _wait_step(0.45)

		VisualCommand.Type.CARD_CORRUPTED:
			var corrupt_card: CardInstance = _find_hand_card_by_id(v_state, cmd.source_id)
			if corrupt_card != null:
				corrupt_card.is_corrupted = true
				if cmd.has_explicit_deltas:
					_apply_unit_deltas(corrupt_card, cmd)
				else:
					var bonus: int = maxi(2, cmd.value)
					corrupt_card.current_attack += bonus
					corrupt_card.current_health += bonus
					corrupt_card.max_health += bonus
			_sync_views(v_state)
			await _wait_step(0.35)

		VisualCommand.Type.CARD_INFUSED:
			var infuse_card: CardInstance = _find_hand_card_by_id(v_state, cmd.source_id)
			if infuse_card != null:
				infuse_card.infuse_progress = cmd.value
				if cmd.tag == "infused" and not infuse_card.is_infused:
					infuse_card.is_infused = true
					if cmd.has_explicit_deltas:
						_apply_unit_deltas(infuse_card, cmd)
					else:
						infuse_card.current_attack += 3
						infuse_card.current_health += 3
						infuse_card.max_health += 3
			_sync_views(v_state)
			await _wait_step(0.35)

		VisualCommand.Type.CREATURE_SUMMONED:
			var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			var hand: Array[CardInstance] = v_state.player_hand if cmd.is_player else v_state.enemy_hand
			var summoned_inst: CardInstance = null
			var found_idx: int = -1
			for i in range(hand.size()):
				if hand[i] != null and hand[i].instance_id == cmd.source_id:
					found_idx = i
					break
			if found_idx == -1:
				for i in range(hand.size()):
					if hand[i] != null and hand[i].creature_def != null and hand[i].creature_def.id == cmd.tag:
						found_idx = i
						break
			if found_idx != -1:
				summoned_inst = hand[found_idx]
				summoned_inst.instance_id = cmd.source_id
				hand.remove_at(found_idx)

			if summoned_inst == null:
				var def: CardDefinition = GameData.get_creature(cmd.tag)
				if def != null:
					var sp: SpellDefinition = _build_visual_spell_from_cmd(def, cmd)
					summoned_inst = CardInstance.create_creature(cmd.source_id, def, cmd.is_player, sp)

			if summoned_inst != null and cmd.slot_index >= 0 and cmd.slot_index < board.size():
				summoned_inst.turns_on_board = 0
				if cmd.spell_id != "":
					var need_snap: bool = summoned_inst.bound_spell == null or summoned_inst.bound_spell.id != cmd.spell_id or summoned_inst.bound_spell.spell_level != maxi(1, cmd.spell_level)
					if need_snap:
						summoned_inst.bound_spell = _build_visual_spell_from_cmd(summoned_inst.creature_def, cmd)
				elif summoned_inst.bound_spell == null and summoned_inst.creature_def != null and summoned_inst.creature_def.default_spell_id != "":
					summoned_inst.bound_spell = _build_visual_spell(summoned_inst.creature_def)
				summoned_inst.spell_cooldown_left = 0
				var has_immediate_atk: bool = summoned_inst.has_charge() or summoned_inst.has_rush()
				summoned_inst.actions_left = summoned_inst.get_max_actions_per_turn() if (has_immediate_atk and not summoned_inst.is_dormant()) else 0
				board[cmd.slot_index] = summoned_inst

			_sync_views(v_state)
			var slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			var dir_y: float = -14.0 if cmd.is_player else 14.0
			await _pulse_control(slot, Vector2(0.0, dir_y))

		VisualCommand.Type.SPELL_CAST:
			var caster_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			var caster: CardInstance = null
			if cmd.slot_index >= 0 and cmd.slot_index < board.size():
				caster = board[cmd.slot_index]
			if caster == null and cmd.source_id >= 0:
				caster = v_state.find_unit_by_id(cmd.source_id)
			if caster != null:
				if cmd.has_explicit_deltas and cmd.cooldown_override >= 0:
					caster.spell_cooldown_left = cmd.cooldown_override
				elif caster.bound_spell != null:
					caster.spell_cooldown_left = maxi(1, caster.bound_spell.cooldown_turns)
			if cmd.target_id >= 0:
				var target_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
				if target_u != null:
					if cmd.has_explicit_deltas:
						_apply_unit_deltas(target_u, cmd)
						if cmd.stun_turns_override >= 0:
							target_u.stun_turns_left = cmd.stun_turns_override
						if cmd.actions_left_override >= 0:
							target_u.actions_left = cmd.actions_left_override
					elif caster != null and caster.bound_spell != null:
						if caster.bound_spell.effect_type == SpellDefinition.EffectType.BUFF_STATS:
							target_u.current_attack += cmd.value
							target_u.current_health += cmd.value
							target_u.max_health += cmd.value
						elif caster.bound_spell.effect_type == SpellDefinition.EffectType.STUN_CONTROL:
							target_u.stun_turns_left = maxi(target_u.stun_turns_left, 1)
							target_u.actions_left = 0
			_sync_views(v_state)
			var dir_y: float = -16.0 if cmd.is_player else 16.0
			await _pulse_control(caster_slot, Vector2(0.0, dir_y))

		VisualCommand.Type.ATTACK_EXECUTED:
			var atk_unit: CardInstance = v_state.find_unit_by_id(cmd.source_id)
			if atk_unit != null:
				if cmd.has_explicit_deltas and cmd.actions_left_override >= 0:
					atk_unit.actions_left = cmd.actions_left_override
				else:
					atk_unit.actions_left = maxi(0, atk_unit.actions_left - 1)
			var atk_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id)
			var dir_y: float = -22.0 if cmd.is_player else 22.0
			await _pulse_control(atk_slot, Vector2(0.0, dir_y))

		VisualCommand.Type.DAMAGE_DEALT:
			if cmd.target_id < 0:
				var target_is_player: bool = not cmd.is_player
				if cmd.has_explicit_deltas:
					_apply_hero_deltas(v_state, target_is_player, cmd)
				elif cmd.is_player:
					v_state.enemy_hp -= cmd.value
				else:
					v_state.player_hp -= cmd.value
				_sync_views(v_state)
				if board_view != null:
					var hero_ctrl: Control = (board_view.enemy_hero_btn as Control) if cmd.is_player else (board_view.top_hud_label as Control)
					await _shake_control(hero_ctrl)
			else:
				var target_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
				if target_u != null:
					if cmd.has_explicit_deltas:
						_apply_unit_deltas(target_u, cmd)
					else:
						target_u.current_health -= cmd.value
				_sync_views(v_state)
				var def_slot: BoardSlot = _find_slot_by_unit_id(cmd.target_id)
				await _shake_control(def_slot)

		VisualCommand.Type.SHIELD_BROKEN:
			var shield_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
			if shield_u != null:
				shield_u.has_divine_shield = false
			_sync_views(v_state)
			var sh_slot: BoardSlot = _find_slot_by_unit_id(cmd.target_id)
			await _shake_control(sh_slot)

		VisualCommand.Type.STEALTH_BROKEN:
			var stealth_id: int = cmd.source_id if cmd.source_id >= 0 else cmd.target_id
			var stealth_u: CardInstance = v_state.find_unit_by_id(stealth_id)
			if stealth_u != null:
				stealth_u.has_stealth = false
			_sync_views(v_state)
			var st_slot: BoardSlot = _find_slot_by_unit_id(stealth_id)
			if st_slot != null and is_instance_valid(st_slot):
				st_slot.modulate = Color.WHITE
				await _pulse_control(st_slot, Vector2(0.0, -8.0))

		VisualCommand.Type.HEAL_APPLIED:
			if cmd.target_id >= 0:
				var healed_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
				if healed_u != null:
					if cmd.has_explicit_deltas:
						_apply_unit_deltas(healed_u, cmd)
					else:
						healed_u.current_health = mini(healed_u.current_health + cmd.value, healed_u.max_health)
			elif cmd.has_explicit_deltas:
				_apply_hero_deltas(v_state, cmd.is_player, cmd)
			elif cmd.is_player:
				var p_cap: int = maxi(v_state.player_max_hp, v_state.config.player_start_hp) if v_state.config != null else v_state.player_max_hp
				v_state.player_hp = mini(v_state.player_hp + cmd.value, p_cap)
			else:
				v_state.enemy_hp = mini(v_state.enemy_hp + cmd.value, v_state.enemy_max_hp)
			_sync_views(v_state)

		VisualCommand.Type.UNIT_DIED:
			var dead_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			await _fade_out_slot(dead_slot)
			var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			var discard: Array[CardDefinition] = v_state.player_discard if cmd.is_player else v_state.enemy_discard
			if cmd.slot_index >= 0 and cmd.slot_index < board.size():
				var dead_u: CardInstance = board[cmd.slot_index]
				if dead_u != null and dead_u.creature_def != null:
					discard.append(dead_u.creature_def)
				board[cmd.slot_index] = null
			if dead_slot != null and is_instance_valid(dead_slot):
				dead_slot.modulate = Color.WHITE
			_sync_views(v_state)

		VisualCommand.Type.UNIT_REBORN:
			var reborn_u: CardInstance = v_state.find_unit_by_id(cmd.source_id)
			if reborn_u == null:
				var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
				if cmd.slot_index >= 0 and cmd.slot_index < board.size():
					reborn_u = board[cmd.slot_index]
			if reborn_u != null:
				reborn_u.reset_for_rebirth()
			_sync_views(v_state)
			var rb_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			if rb_slot == null:
				rb_slot = _find_slot_by_unit_id(cmd.source_id)
			await _pulse_control(rb_slot, Vector2(0.0, -16.0))

		VisualCommand.Type.DEATHRATTLE_TRIGGERED:
			_sync_views(v_state)
			var dr_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id)
			if dr_slot == null and cmd.slot_index >= 0:
				dr_slot = _get_slot(cmd.is_player, cmd.slot_index)
			if dr_slot != null:
				await _pulse_control(dr_slot, Vector2(0.0, -10.0))
			else:
				await _wait_step(0.35)

		VisualCommand.Type.ABILITY_TRIGGERED:
			if cmd.has_explicit_deltas:
				if cmd.tag == "absorb" or cmd.tag == "magnetic":
					var merged_target: CardInstance = v_state.find_unit_by_id(cmd.source_id)
					var merged_card: CardInstance = _remove_hand_card_by_id(v_state, cmd.target_id, cmd.is_player)
					if merged_target != null:
						_apply_unit_deltas(merged_target, cmd)
						if merged_card != null:
							merged_target.merge_tags_from(merged_card.active_tags)
				elif cmd.tag == "adj_buff" or cmd.tag == "death_buff":
					for uid: int in cmd.affected_ids:
						var aoe_u: CardInstance = v_state.find_unit_by_id(uid)
						if aoe_u != null:
							_apply_unit_deltas(aoe_u, cmd)
							_apply_status_overrides(aoe_u, cmd)
				else:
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
						_apply_unit_deltas(src_u, cmd)
						_apply_status_overrides(src_u, cmd)
			_sync_views(v_state)
			var ab_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id)
			if ab_slot == null and cmd.slot_index >= 0:
				ab_slot = _get_slot(cmd.is_player, cmd.slot_index)
			if ab_slot != null:
				await _pulse_control(ab_slot, Vector2(0.0, -10.0))

		VisualCommand.Type.ENV_PROGRESS:
			var prep_prog: ZoneEffect = v_state.player_prepared_env if cmd.is_player else v_state.enemy_prepared_env
			if prep_prog != null:
				prep_prog.current_progress = cmd.value
			_sync_views(v_state)

		VisualCommand.Type.ENV_ACTIVATED:
			var prep_act: ZoneEffect = v_state.player_prepared_env if cmd.is_player else v_state.enemy_prepared_env
			var env_copy: ZoneEffect = null
			if prep_act != null and (cmd.tag == "" or prep_act.id == cmd.tag):
				prep_act.current_progress = 0
				env_copy = prep_act.clone_runtime()
			elif cmd.tag != "":
				var env_def: ZoneEffect = GameData.get_environment(cmd.tag)
				if env_def != null:
					env_copy = env_def.clone_runtime()
			if env_copy != null:
				env_copy.owner_is_player = cmd.is_player
				env_copy.remaining_turns = maxi(1, cmd.value)
				if env_copy.replace_mode == ZoneEffect.ReplaceMode.OWN_HALF_ONLY:
					if cmd.is_player:
						v_state.player_half_env = env_copy
					else:
						v_state.enemy_half_env = env_copy
				else:
					v_state.player_half_env = env_copy.clone_runtime()
					v_state.enemy_half_env = env_copy.clone_runtime()
			_sync_views(v_state)
			if board_view != null:
				var act_ctrl: Control = (board_view.player_env_indicator if cmd.is_player else board_view.enemy_env_indicator) as Control
				await _pulse_control(act_ctrl, Vector2(0.0, -8.0 if cmd.is_player else 8.0))
			else:
				await _wait_step(0.45)

		VisualCommand.Type.ENV_TICKED:
			var own_half: ZoneEffect = v_state.player_half_env if cmd.is_player else v_state.enemy_half_env
			if cmd.has_explicit_deltas:
				if cmd.has_unit_stat_delta():
					for uid: int in cmd.affected_ids:
						var env_u: CardInstance = v_state.find_unit_by_id(uid)
						if env_u != null:
							_apply_unit_deltas(env_u, cmd)
			elif own_half != null and own_half.id == cmd.tag and own_half.owner_is_player == cmd.is_player:
				if own_half.effect_id == "ally_buff" or own_half.effect_id == "wrath_surge":
					var pwr: int = maxi(1, cmd.value)
					var own_board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
					for u in own_board:
						if u != null and u.current_health > 0 and not u.is_dormant():
							u.current_attack += pwr
							u.current_health += pwr
							u.max_health += pwr
			_sync_views(v_state)
			if board_view != null:
				var tick_ctrl: Control = null
				if own_half != null and own_half.id == cmd.tag and own_half.owner_is_player == cmd.is_player:
					tick_ctrl = (board_view.player_env_indicator if cmd.is_player else board_view.enemy_env_indicator) as Control
				else:
					tick_ctrl = (board_view.enemy_env_indicator if cmd.is_player else board_view.player_env_indicator) as Control
				if tick_ctrl != null:
					await _pulse_control(tick_ctrl, Vector2(0.0, -6.0 if cmd.is_player else 6.0))
				else:
					await _wait_step(0.35)
			else:
				await _wait_step(0.35)

		VisualCommand.Type.ENV_EXPIRED, VisualCommand.Type.ENV_HALF_CLEANSED:
			if cmd.is_player:
				v_state.player_half_env = null
			else:
				v_state.enemy_half_env = null
			_sync_views(v_state)
			await _wait_step(0.3)

		_:
			pass


func _get_slot(is_player: bool, slot_index: int) -> BoardSlot:
	if board_view == null:
		return null
	var list: Array[BoardSlot] = board_view.player_slots if is_player else board_view.enemy_slots
	if slot_index >= 0 and slot_index < list.size():
		return list[slot_index]
	return null


func _find_slot_by_unit_id(unit_id: int) -> BoardSlot:
	if unit_id < 0 or board_view == null:
		return null
	for s in board_view.player_slots:
		if s != null and s.unit != null and s.unit.instance_id == unit_id:
			return s
	for s in board_view.enemy_slots:
		if s != null and s.unit != null and s.unit.instance_id == unit_id:
			return s
	return null


func _find_hand_card_by_id(v_state: BattleState, card_id: int) -> CardInstance:
	if v_state == null or card_id < 0:
		return null
	for c in v_state.player_hand:
		if c != null and c.instance_id == card_id:
			return c
	for c in v_state.enemy_hand:
		if c != null and c.instance_id == card_id:
			return c
	return null


func _wait_step(mult: float = 1.0) -> void:
	var wait_time: float = step_delay * mult
	if wait_time <= 0.0 or not is_inside_tree():
		return
	var tw: Tween = create_tween()
	tw.tween_interval(wait_time)
	await tw.finished


func _pulse_control(ctrl: Control, offset: Vector2) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return
	ctrl.offset_transform_enabled = true
	var dur: float = maxf(0.06, step_delay * 0.45)
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "offset_transform_position", offset, dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2.ZERO, dur)
	await tw.finished


func _shake_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return
	ctrl.offset_transform_enabled = true
	var dur: float = maxf(0.04, step_delay * 0.25)
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "offset_transform_position", Vector2(-7.0, 0.0), dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2(7.0, 0.0), dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2.ZERO, dur)
	await tw.finished


func _fade_out_slot(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return
	var dur: float = maxf(0.08, step_delay * 0.5)
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "modulate:a", 0.0, dur)
	await tw.finished


func _format_safe_0(key: String) -> String:
	var txt: String = tr(key)
	return "" if txt == key else txt


func _format_safe_1(key: String, arg: Variant) -> String:
	var fmt: String = tr(key)
	if fmt == key:
		return ""
	return (fmt % arg) if fmt.count("%") == 1 else fmt


func _format_safe_2(key: String, arg1: Variant, arg2: Variant) -> String:
	var fmt: String = tr(key)
	if fmt == key:
		return ""
	return (fmt % [arg1, arg2]) if fmt.count("%") == 2 else fmt


func _format_command(cmd: VisualCommand, state: BattleState) -> String:
	match cmd.type:
		VisualCommand.Type.TURN_STARTED:
			var turn_key: String = "LOG_TURN_PLAYER" if cmd.is_player else "LOG_TURN_BOSS"
			return _format_safe_1(turn_key, cmd.value)
		VisualCommand.Type.MANA_LOCKED_CHANGED:
			return _format_safe_1("LOG_MANA_LOCKED", cmd.value)
		VisualCommand.Type.CREATURE_SUMMONED:
			var def: CardDefinition = GameData.get_creature(cmd.tag)
			var c_name: String = tr(def.name_key) if def != null else cmd.tag
			var sum_key: String = "LOG_SUMMON_PLAYER" if cmd.is_player else "LOG_SUMMON_BOSS"
			return _format_safe_1(sum_key, c_name)
		VisualCommand.Type.SPELL_CAST:
			var sp: SpellDefinition = GameData.get_spell(cmd.tag)
			var sp_name: String = tr(sp.name_key) if sp != null else cmd.tag
			var sp_key: String = "LOG_SPELL_PLAYER" if cmd.is_player else "LOG_SPELL_BOSS"
			return _format_safe_2(sp_key, sp_name, cmd.value)
		VisualCommand.Type.ATTACK_EXECUTED:
			var atk_name: String = _resolve_unit_name(state, cmd.source_id)
			if cmd.target_id < 0:
				return _format_safe_2("LOG_ATTACK_HERO", atk_name, cmd.value)
			return _format_safe_2("LOG_ATTACK_UNIT", atk_name, cmd.value)
		VisualCommand.Type.SHIELD_BROKEN:
			return _format_safe_0("LOG_SHIELD_BROKEN")
		VisualCommand.Type.STEALTH_BROKEN:
			return _format_safe_0("LOG_STEALTH_BROKEN")
		VisualCommand.Type.HEAL_APPLIED:
			var heal_key: String = "LOG_HEAL_PLAYER" if cmd.is_player else "LOG_HEAL_BOSS"
			return _format_safe_1(heal_key, cmd.value)
		VisualCommand.Type.UNIT_DIED:
			return _format_safe_0("LOG_UNIT_DIED")
		VisualCommand.Type.UNIT_REBORN:
			return _format_safe_0("LOG_UNIT_REBORN")
		VisualCommand.Type.DEATHRATTLE_TRIGGERED:
			return _format_safe_0("LOG_DEATHRATTLE")
		VisualCommand.Type.ABILITY_TRIGGERED:
			var ab_name_key: String = TraitRegistry.get_name_key(cmd.tag)
			if ab_name_key == "":
				return ""
			var localized_ab: String = tr(ab_name_key)
			if localized_ab == ab_name_key:
				return ""
			return _format_safe_1("LOG_ABILITY_TRIGGERED", localized_ab)
		VisualCommand.Type.CARD_CORRUPTED:
			return _format_safe_0("LOG_CARD_CORRUPTED")
		VisualCommand.Type.CARD_INFUSED:
			return _format_safe_0("LOG_CARD_INFUSED") if cmd.tag == "infused" else ""
		VisualCommand.Type.CURSE_ADDED:
			return _format_safe_0("LOG_CURSE_ADDED")
		VisualCommand.Type.TRAP_TRIGGERED:
			return _format_safe_0("LOG_TRAP_TRIGGERED")
		VisualCommand.Type.ENV_ACTIVATED:
			var z_act: ZoneEffect = GameData.get_environment(cmd.tag)
			var z_act_name: String = tr(z_act.name_key) if z_act != null else cmd.tag
			var env_key: String = "LOG_ENV_ACTIVATED_P" if cmd.is_player else "LOG_ENV_ACTIVATED_E"
			return _format_safe_1(env_key, z_act_name)
		VisualCommand.Type.ENV_TICKED:
			var z_tick: ZoneEffect = GameData.get_environment(cmd.tag)
			var z_tick_name: String = tr(z_tick.name_key) if z_tick != null else cmd.tag
			return _format_safe_2("LOG_ENV_TICKED", z_tick_name, cmd.value)
		VisualCommand.Type.DECK_RESHUFFLED:
			var r_key: String = "LOG_RESHUFFLE_P" if cmd.is_player else "LOG_RESHUFFLE_E"
			return _format_safe_0(r_key)
		VisualCommand.Type.CARD_BURNED:
			return _format_safe_0("LOG_CARD_BURNED")
		_:
			return ""


func _resolve_unit_name(state: BattleState, unit_id: int) -> String:
	var u: CardInstance = state.find_unit_by_id(unit_id)
	if u != null and u.creature_def != null:
		return tr(u.creature_def.name_key)
	return "?"
