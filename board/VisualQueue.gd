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


func _build_visual_spell(def: CardDefinition, is_player: bool) -> SpellDefinition:
	var spell_id: String = def.default_spell_id
	var level: int = 1
	if is_player and SaveManager.owned_creatures.has(def.id):
		var entry: Dictionary = SaveManager.owned_creatures[def.id]
		spell_id = str(entry.get("equipped_spell_id", spell_id))
		level = int(entry.get("spell_level", 1))
	var base_sp: SpellDefinition = GameData.get_spell(spell_id)
	if base_sp == null:
		return null
	var sp_copy: SpellDefinition = base_sp.duplicate()
	sp_copy.spell_level = level
	return sp_copy


func _apply_and_animate(cmd: VisualCommand, v_state: BattleState) -> void:
	match cmd.type:
		VisualCommand.Type.TURN_STARTED:
			v_state.is_player_turn = cmd.is_player
			if cmd.is_player:
				v_state.turn_number = cmd.value
				v_state.player_max_mana = mini(v_state.player_max_mana + 1, v_state.config.max_mana_cap) if v_state.turn_number > 1 else v_state.config.start_mana
				v_state.player_mana = v_state.player_max_mana
			else:
				v_state.enemy_max_mana = mini(v_state.enemy_max_mana + 1, v_state.config.max_mana_cap) if v_state.turn_number > 1 else v_state.config.start_mana
				v_state.enemy_mana = v_state.enemy_max_mana

			var ended_board: Array[CardInstance] = v_state.enemy_board if cmd.is_player else v_state.player_board
			for u in ended_board:
				if u != null and u.stun_turns_left > 0:
					u.stun_turns_left = maxi(0, u.stun_turns_left - 1)

			var turn_board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			for u in turn_board:
				if u != null:
					u.turns_on_board += 1
					var dormant_left: int = int(u.get("dormant_turns_left"))
					if dormant_left > 0:
						u.set("dormant_turns_left", dormant_left - 1)
						u.actions_left = 0
					else:
						u.actions_left = 0 if u.is_stunned else 1
					if u.spell_cooldown_left > 0:
						u.spell_cooldown_left -= 1
			_sync_views(v_state)
			await _wait_step(0.5)

		VisualCommand.Type.MANA_CHANGED:
			if cmd.is_player:
				v_state.player_mana = cmd.value
			else:
				v_state.enemy_mana = cmd.value
			_sync_views(v_state)

		VisualCommand.Type.MANA_LOCKED_CHANGED:
			if cmd.is_player:
				v_state.set("player_locked_mana", cmd.value)
			else:
				v_state.set("enemy_locked_mana", cmd.value)
			_sync_views(v_state)
			await _wait_step(0.3)

		VisualCommand.Type.CARD_DRAWN:
			var deck: Array[CardDefinition] = v_state.player_deck if cmd.is_player else v_state.enemy_deck
			var hand: Array[CardInstance] = v_state.player_hand if cmd.is_player else v_state.enemy_hand
			if not deck.is_empty():
				deck.pop_back()
			var def: CardDefinition = GameData.get_creature(cmd.tag)
			if def != null:
				var sp: SpellDefinition = _build_visual_spell(def, cmd.is_player)
				hand.append(CardInstance.create_creature(cmd.source_id, def, cmd.is_player, sp))
			_sync_views(v_state)

		VisualCommand.Type.CURSE_ADDED:
			var curse_def: CardDefinition = GameData.get_creature(cmd.tag)
			var hand: Array[CardInstance] = v_state.player_hand if cmd.is_player else v_state.enemy_hand
			if curse_def != null:
				hand.append(CardInstance.create_creature(cmd.source_id, curse_def, cmd.is_player, null))
			_sync_views(v_state)
			await _wait_step(0.45)

		VisualCommand.Type.TRAP_TRIGGERED:
			_sync_views(v_state)
			if board_view != null:
				var target_ctrl: Control = (board_view.top_hud_label as Control) if cmd.is_player else (board_view.enemy_hero_btn as Control)
				await _shake_control(target_ctrl)
			else:
				await _wait_step(0.45)

		VisualCommand.Type.CARD_CORRUPTED, VisualCommand.Type.CARD_INFUSED:
			var target_card: CardInstance = _find_hand_card_by_id(v_state, cmd.source_id)
			if target_card != null:
				if cmd.type == VisualCommand.Type.CARD_CORRUPTED:
					target_card.set("corrupt_count", int(target_card.get("corrupt_count")) + 1)
				else:
					target_card.set("infuse_progress", cmd.value)
				target_card.current_attack += 1
				target_card.current_health += 1
				target_card.max_health += 1
			_sync_views(v_state)
			await _wait_step(0.35)

		VisualCommand.Type.CREATURE_SUMMONED:
			var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			var hand: Array[CardInstance] = v_state.player_hand if cmd.is_player else v_state.enemy_hand
			var summoned_inst: CardInstance = null
			for i in range(hand.size()):
				if hand[i].creature_def != null and hand[i].creature_def.id == cmd.tag:
					summoned_inst = hand[i]
					summoned_inst.instance_id = cmd.source_id
					hand.remove_at(i)
					break

			var def: CardDefinition = GameData.get_creature(cmd.tag)
			if summoned_inst == null and def != null:
				var sp: SpellDefinition = _build_visual_spell(def, cmd.is_player)
				summoned_inst = CardInstance.create_creature(cmd.source_id, def, cmd.is_player, sp)

			if summoned_inst != null and cmd.slot_index >= 0 and cmd.slot_index < board.size():
				var has_immediate_atk: bool = def != null and (def.tags.has("charge") or def.tags.has("rush_attack"))
				summoned_inst.actions_left = 1 if has_immediate_atk else 0
				board[cmd.slot_index] = summoned_inst
				var cost: int = summoned_inst.current_mana_cost
				if cmd.is_player:
					v_state.player_mana = maxi(0, v_state.player_mana - cost)
				else:
					v_state.enemy_mana = maxi(0, v_state.enemy_mana - cost)

			_sync_views(v_state)
			var slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			var dir_y: float = -14.0 if cmd.is_player else 14.0
			await _pulse_control(slot, Vector2(0.0, dir_y))

		VisualCommand.Type.SPELL_CAST:
			var caster_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			if cmd.slot_index >= 0 and cmd.slot_index < board.size() and board[cmd.slot_index] != null:
				var caster: CardInstance = board[cmd.slot_index]
				if caster.bound_spell != null:
					if cmd.is_player:
						v_state.player_mana = maxi(0, v_state.player_mana - caster.bound_spell.mana_cost)
					else:
						v_state.enemy_mana = maxi(0, v_state.enemy_mana - caster.bound_spell.mana_cost)
					caster.spell_cooldown_left = maxi(1, caster.bound_spell.cooldown_turns)
					if cmd.target_id >= 0:
						var target_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
						if target_u != null:
							if caster.bound_spell.effect_type == SpellDefinition.EffectType.BUFF_STATS:
								target_u.current_attack += cmd.value
								target_u.current_health += cmd.value
								target_u.max_health += cmd.value
							elif caster.bound_spell.effect_type == SpellDefinition.EffectType.STUN_CONTROL:
								target_u.is_stunned = true
								target_u.actions_left = 0
			_sync_views(v_state)
			var dir_y: float = -16.0 if cmd.is_player else 16.0
			await _pulse_control(caster_slot, Vector2(0.0, dir_y))

		VisualCommand.Type.ATTACK_EXECUTED:
			var atk_unit: CardInstance = v_state.find_unit_by_id(cmd.source_id)
			if atk_unit != null:
				atk_unit.actions_left = maxi(0, atk_unit.actions_left - 1)
			var atk_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id)
			var dir_y: float = -22.0 if cmd.is_player else 22.0
			await _pulse_control(atk_slot, Vector2(0.0, dir_y))

		VisualCommand.Type.DAMAGE_DEALT:
			if cmd.target_id < 0:
				if cmd.is_player:
					v_state.enemy_hp -= cmd.value
					_sync_views(v_state)
					if board_view != null:
						await _shake_control(board_view.enemy_hero_btn)
				else:
					v_state.player_hp -= cmd.value
					_sync_views(v_state)
					if board_view != null:
						await _shake_control(board_view.top_hud_label)
			else:
				var target_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
				if target_u != null:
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
			var stealth_u: CardInstance = v_state.find_unit_by_id(cmd.source_id if cmd.source_id >= 0 else cmd.target_id)
			if stealth_u != null:
				stealth_u.set("is_stealthed", false)
			_sync_views(v_state)
			var st_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id if cmd.source_id >= 0 else cmd.target_id)
			if st_slot != null and is_instance_valid(st_slot):
				st_slot.modulate = Color.WHITE
				await _pulse_control(st_slot, Vector2(0.0, -8.0))

		VisualCommand.Type.HEAL_APPLIED:
			if cmd.target_id >= 0:
				var healed_u: CardInstance = v_state.find_unit_by_id(cmd.target_id)
				if healed_u != null:
					healed_u.current_health = mini(healed_u.current_health + cmd.value, healed_u.max_health)
			elif cmd.is_player:
				v_state.player_hp = mini(v_state.player_hp + cmd.value, v_state.config.player_start_hp)
			else:
				v_state.enemy_hp = mini(v_state.enemy_hp + cmd.value, v_state.enemy_max_hp)
			_sync_views(v_state)

		VisualCommand.Type.UNIT_DIED:
			var dead_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			await _fade_out_slot(dead_slot)
			var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			if cmd.slot_index >= 0 and cmd.slot_index < board.size():
				board[cmd.slot_index] = null
			if dead_slot != null and is_instance_valid(dead_slot):
				dead_slot.modulate = Color.WHITE
			_sync_views(v_state)

		VisualCommand.Type.UNIT_REBORN:
			var board: Array[CardInstance] = v_state.player_board if cmd.is_player else v_state.enemy_board
			var reborn_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			if cmd.slot_index >= 0 and cmd.slot_index < board.size():
				var u: CardInstance = board[cmd.slot_index]
				if u != null:
					u.set("dormant_turns_left", 0)
					if cmd.value > 0:
						u.current_attack = cmd.value
				elif cmd.tag != "":
					var def: CardDefinition = GameData.get_creature(cmd.tag)
					if def != null:
						var sp: SpellDefinition = _build_visual_spell(def, cmd.is_player)
						var new_u: CardInstance = CardInstance.create_creature(cmd.source_id, def, cmd.is_player, sp)
						if cmd.value > 0:
							new_u.current_attack = cmd.value
						board[cmd.slot_index] = new_u
			_sync_views(v_state)
			if reborn_slot != null and is_instance_valid(reborn_slot):
				reborn_slot.modulate = Color(1.0, 0.85, 0.45, 1.0)
				await _pulse_control(reborn_slot, Vector2(0.0, -18.0))
				if is_instance_valid(reborn_slot):
					reborn_slot.modulate = Color.WHITE

		VisualCommand.Type.ABILITY_TRIGGERED:
			var focus_id: int = cmd.source_id if cmd.source_id >= 0 else cmd.target_id
			var focus_slot: BoardSlot = _find_slot_by_unit_id(focus_id)
			if focus_slot == null and cmd.slot_index >= 0:
				focus_slot = _get_slot(cmd.is_player, cmd.slot_index)
			_sync_views(v_state)
			if focus_slot != null:
				await _pulse_control(focus_slot, Vector2(0.0, -10.0))
			else:
				await _wait_step(0.3)

		VisualCommand.Type.ENV_ACTIVATED:
			var prep: ZoneEffect = v_state.player_prepared_env if cmd.is_player else v_state.enemy_prepared_env
			if prep != null:
				prep.current_progress = 0
				var env_copy: ZoneEffect = prep.clone_runtime()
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
			await _wait_step(0.5)

		VisualCommand.Type.ENV_PROGRESS:
			var prep: ZoneEffect = v_state.player_prepared_env if cmd.is_player else v_state.enemy_prepared_env
			if prep != null:
				prep.current_progress = cmd.value
			_sync_views(v_state)

		VisualCommand.Type.ENV_EXPIRED:
			if cmd.is_player:
				v_state.player_half_env = null
			else:
				v_state.enemy_half_env = null
			_sync_views(v_state)

		VisualCommand.Type.DECK_RESHUFFLED, VisualCommand.Type.CARD_BURNED:
			await _wait_step(0.4)

		VisualCommand.Type.GAME_OVER:
			v_state.game_over = true
			v_state.player_won = cmd.is_player
			_sync_views(v_state)


func _find_hand_card_by_id(v_state: BattleState, card_id: int) -> CardInstance:
	if card_id < 0 or v_state == null:
		return null
	for c in v_state.player_hand:
		if c != null and c.instance_id == card_id:
			return c
	for c in v_state.enemy_hand:
		if c != null and c.instance_id == card_id:
			return c
	return null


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


func _wait_step(mult: float = 1.0) -> void:
	var dur: float = step_delay * mult
	if dur <= 0.0 or not is_inside_tree():
		return
	var tw: Tween = create_tween()
	tw.tween_interval(dur)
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
	tw.tween_property(ctrl, "offset_transform_position", Vector2(-8.0, 0.0), dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2(8.0, 0.0), dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2.ZERO, dur)
	await tw.finished


func _fade_out_slot(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return
	var dur: float = maxf(0.08, step_delay * 0.5)
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "modulate:a", 0.15, dur)
	await tw.finished


func _fmt(key: String, args: Array = []) -> String:
	var template: String = tr(key)
	if args.is_empty():
		return template
	if not template.contains("%"):
		var parts := PackedStringArray()
		for a in args:
			parts.append(str(a))
		return "%s: %s" % [template, ", ".join(parts)]
	if args.size() == 1:
		return template % args[0]
	return template % args


func _format_command(cmd: VisualCommand, state: BattleState) -> String:
	match cmd.type:
		VisualCommand.Type.TURN_STARTED:
			return _fmt("LOG_TURN_PLAYER" if cmd.is_player else "LOG_TURN_BOSS", [cmd.value])
		VisualCommand.Type.CREATURE_SUMMONED:
			var def: CardDefinition = GameData.get_creature(cmd.tag)
			var c_name: String = tr(def.name_key) if def != null else cmd.tag
			return _fmt("LOG_SUMMON_PLAYER" if cmd.is_player else "LOG_SUMMON_BOSS", [c_name])
		VisualCommand.Type.SPELL_CAST:
			var sp: SpellDefinition = GameData.get_spell(cmd.tag)
			var sp_name: String = tr(sp.name_key) if sp != null else cmd.tag
			return _fmt("LOG_SPELL_PLAYER" if cmd.is_player else "LOG_SPELL_BOSS", [sp_name, cmd.value])
		VisualCommand.Type.ATTACK_EXECUTED:
			var atk_name: String = _resolve_unit_name(state, cmd.source_id)
			var key: String = "LOG_ATTACK_HERO" if cmd.target_id < 0 else "LOG_ATTACK_UNIT"
			return _fmt(key, [atk_name, cmd.value])
		VisualCommand.Type.SHIELD_BROKEN:
			return _fmt("LOG_SHIELD_BROKEN")
		VisualCommand.Type.STEALTH_BROKEN:
			return _fmt("LOG_STEALTH_BROKEN")
		VisualCommand.Type.HEAL_APPLIED:
			return _fmt("LOG_HEAL_PLAYER" if cmd.is_player else "LOG_HEAL_BOSS", [cmd.value])
		VisualCommand.Type.UNIT_DIED:
			return _fmt("LOG_UNIT_DIED")
		VisualCommand.Type.UNIT_REBORN:
			return _fmt("LOG_UNIT_REBORN")
		VisualCommand.Type.DEATHRATTLE_TRIGGERED:
			return _fmt("LOG_DEATHRATTLE")
		VisualCommand.Type.ABILITY_TRIGGERED:
			var prop_label: String = tr(cmd.tag) if cmd.tag != "" else ""
			return _fmt("LOG_ABILITY_TRIGGERED", [prop_label])
		VisualCommand.Type.CARD_CORRUPTED:
			return _fmt("LOG_CARD_CORRUPTED")
		VisualCommand.Type.CARD_INFUSED:
			return _fmt("LOG_CARD_INFUSED")
		VisualCommand.Type.CURSE_ADDED:
			return _fmt("LOG_CURSE_ADDED")
		VisualCommand.Type.TRAP_TRIGGERED:
			return _fmt("LOG_TRAP_TRIGGERED")
		VisualCommand.Type.MANA_LOCKED_CHANGED:
			return _fmt("LOG_MANA_LOCKED", [cmd.value])
		VisualCommand.Type.ENV_ACTIVATED:
			var z: ZoneEffect = GameData.get_environment(cmd.tag)
			var z_name: String = tr(z.name_key) if z != null else cmd.tag
			return _fmt("LOG_ENV_ACTIVATED_P" if cmd.is_player else "LOG_ENV_ACTIVATED_E", [z_name])
		VisualCommand.Type.ENV_TICKED:
			var z: ZoneEffect = GameData.get_environment(cmd.tag)
			var z_name: String = tr(z.name_key) if z != null else cmd.tag
			return _fmt("LOG_ENV_TICKED", [z_name, cmd.value])
		VisualCommand.Type.DECK_RESHUFFLED:
			return _fmt("LOG_RESHUFFLE_P" if cmd.is_player else "LOG_RESHUFFLE_E")
		VisualCommand.Type.CARD_BURNED:
			return _fmt("LOG_CARD_BURNED")
		_:
			return ""


func _resolve_unit_name(state: BattleState, unit_id: int) -> String:
	var u: CardInstance = state.find_unit_by_id(unit_id)
	if u != null and u.creature_def != null:
		return tr(u.creature_def.name_key)
	return "?"
