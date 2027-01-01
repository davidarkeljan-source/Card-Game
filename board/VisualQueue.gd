class_name VisualQueue
extends Node

signal queue_finished

var is_playing: bool = false
var step_delay: float = 0.34
var board_view: BoardView = null
var boss_view: BossView = null

var _active_tweens: Array[Tween] = []


func _exit_tree() -> void:
	_kill_active_tweens()
	if board_view != null and is_instance_valid(board_view):
		board_view.display_state = null
	var was_playing: bool = is_playing
	is_playing = false
	board_view = null
	boss_view = null
	if was_playing:
		queue_finished.emit()


func play_commands(commands: Array[VisualCommand], pre_state: BattleState, final_state: BattleState) -> void:
	if commands.is_empty():
		if board_view != null and is_instance_valid(board_view):
			board_view.display_state = null
		if final_state != null:
			_sync_views(final_state)
		queue_finished.emit()
		return

	var base_state: BattleState = pre_state if pre_state != null else final_state
	if base_state == null:
		queue_finished.emit()
		return

	is_playing = true
	var visual_state: BattleState = base_state.clone()
	if board_view != null and is_instance_valid(board_view):
		board_view.display_state = visual_state
	_sync_views(visual_state)

	for cmd: VisualCommand in commands:
		if not is_inside_tree():
			is_playing = false
			if board_view != null and is_instance_valid(board_view):
				board_view.display_state = null
			queue_finished.emit()
			return
		var log_text: String = _format_command(cmd, visual_state)
		if log_text != "":
			EventBus.battle_log_message.emit(log_text)

		await _apply_and_animate(cmd, visual_state)
		if not is_inside_tree():
			is_playing = false
			if board_view != null and is_instance_valid(board_view):
				board_view.display_state = null
			queue_finished.emit()
			return

	is_playing = false
	if board_view != null and is_instance_valid(board_view):
		board_view.display_state = null
	if final_state != null:
		BossMoodEvaluator.evaluate(final_state)
		_sync_views(final_state)
	queue_finished.emit()


func _sync_views(state: BattleState) -> void:
	if board_view != null and is_instance_valid(board_view):
		board_view.refresh_all()
	if boss_view != null and is_instance_valid(boss_view):
		boss_view.refresh_stats(state)


func _apply_and_animate(cmd: VisualCommand, v_state: BattleState) -> void:
	match cmd.type:
		VisualCommand.Type.TURN_STARTED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			await _wait_step(0.5)
			if not is_inside_tree():
				return

		VisualCommand.Type.MANA_LOCKED_CHANGED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			await _wait_step(0.3)
			if not is_inside_tree():
				return

		VisualCommand.Type.CARD_BURNED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			await _wait_step(0.3)
			if not is_inside_tree():
				return

		VisualCommand.Type.CURSE_ADDED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			await _wait_step(0.45)
			if not is_inside_tree():
				return

		VisualCommand.Type.TRAP_TRIGGERED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			if board_view != null and is_instance_valid(board_view):
				var target_ctrl: Control = (board_view.top_hud_label as Control) if cmd.is_player else (board_view.enemy_hero_btn as Control)
				await _shake_control(target_ctrl)
			else:
				await _wait_step(0.45)
			if not is_inside_tree():
				return

		VisualCommand.Type.CARD_CORRUPTED, VisualCommand.Type.CARD_INFUSED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			await _wait_step(0.35)
			if not is_inside_tree():
				return

		VisualCommand.Type.CREATURE_SUMMONED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			var slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			var dir_y: float = -14.0 if cmd.is_player else 14.0
			await _pulse_control(slot, Vector2(0.0, dir_y))
			if not is_inside_tree():
				return

		VisualCommand.Type.SPELL_CAST:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			var caster_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			var dir_y: float = -16.0 if cmd.is_player else 16.0
			await _pulse_control(caster_slot, Vector2(0.0, dir_y))
			if not is_inside_tree():
				return

		VisualCommand.Type.ATTACK_EXECUTED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			var atk_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id)
			var dir_y: float = -22.0 if cmd.is_player else 22.0
			await _pulse_control(atk_slot, Vector2(0.0, dir_y))
			if not is_inside_tree():
				return

		VisualCommand.Type.DAMAGE_DEALT:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			if cmd.target_id < 0:
				if board_view != null and is_instance_valid(board_view):
					var hero_ctrl: Control = (board_view.enemy_hero_btn as Control) if cmd.is_player else (board_view.top_hud_label as Control)
					await _shake_control(hero_ctrl)
			else:
				var def_slot: BoardSlot = _find_slot_by_unit_id(cmd.target_id)
				await _shake_control(def_slot)
			if not is_inside_tree():
				return

		VisualCommand.Type.SHIELD_BROKEN:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			var sh_slot: BoardSlot = _find_slot_by_unit_id(cmd.target_id)
			await _shake_control(sh_slot)
			if not is_inside_tree():
				return

		VisualCommand.Type.STEALTH_BROKEN:
			var stealth_id: int = cmd.source_id if cmd.source_id >= 0 else cmd.target_id
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			var st_slot: BoardSlot = _find_slot_by_unit_id(stealth_id)
			if st_slot != null and is_instance_valid(st_slot):
				st_slot.modulate = Color.WHITE
				await _pulse_control(st_slot, Vector2(0.0, -8.0))
				if not is_inside_tree():
					return

		VisualCommand.Type.UNIT_DIED:
			var dead_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			await _fade_out_slot(dead_slot)
			if not is_inside_tree():
				return
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			if dead_slot != null and is_instance_valid(dead_slot):
				dead_slot.modulate = Color.WHITE
			_sync_views(v_state)

		VisualCommand.Type.UNIT_REBORN:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			var rb_slot: BoardSlot = _get_slot(cmd.is_player, cmd.slot_index)
			if rb_slot == null:
				rb_slot = _find_slot_by_unit_id(cmd.source_id)
			await _pulse_control(rb_slot, Vector2(0.0, -16.0))
			if not is_inside_tree():
				return

		VisualCommand.Type.DEATHRATTLE_TRIGGERED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			var dr_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id)
			if dr_slot == null and cmd.slot_index >= 0:
				dr_slot = _get_slot(cmd.is_player, cmd.slot_index)
			if dr_slot != null:
				await _pulse_control(dr_slot, Vector2(0.0, -10.0))
			else:
				await _wait_step(0.35)
			if not is_inside_tree():
				return

		VisualCommand.Type.ABILITY_TRIGGERED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			var ab_slot: BoardSlot = _find_slot_by_unit_id(cmd.source_id)
			if ab_slot == null and cmd.slot_index >= 0:
				ab_slot = _get_slot(cmd.is_player, cmd.slot_index)
			if ab_slot != null:
				await _pulse_control(ab_slot, Vector2(0.0, -10.0))
				if not is_inside_tree():
					return

		VisualCommand.Type.ENV_ACTIVATED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			if board_view != null and is_instance_valid(board_view):
				var act_ctrl: Control = (board_view.player_env_indicator if cmd.is_player else board_view.enemy_env_indicator) as Control
				await _pulse_control(act_ctrl, Vector2(0.0, -8.0 if cmd.is_player else 8.0))
			else:
				await _wait_step(0.45)
			if not is_inside_tree():
				return

		VisualCommand.Type.ENV_TICKED:
			var own_half: ZoneEffect = v_state.player_half_env if cmd.is_player else v_state.enemy_half_env
			var pulse_player_side: bool = cmd.is_player
			if cmd.env_remaining_override < 0:
				var is_own_side_effect: bool = own_half != null and own_half.id == cmd.tag and own_half.owner_is_player == cmd.is_player
				pulse_player_side = cmd.is_player if is_own_side_effect else not cmd.is_player
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			if board_view != null and is_instance_valid(board_view):
				var tick_ctrl: Control = (board_view.player_env_indicator if pulse_player_side else board_view.enemy_env_indicator) as Control
				if tick_ctrl != null:
					await _pulse_control(tick_ctrl, Vector2(0.0, -6.0 if pulse_player_side else 6.0))
				else:
					await _wait_step(0.35)
			else:
				await _wait_step(0.35)
			if not is_inside_tree():
				return

		VisualCommand.Type.ENV_EXPIRED, VisualCommand.Type.ENV_HALF_CLEANSED:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)
			await _wait_step(0.3)
			if not is_inside_tree():
				return

		VisualCommand.Type.MANA_CHANGED, VisualCommand.Type.DECK_RESHUFFLED, VisualCommand.Type.CARD_DRAWN, VisualCommand.Type.HEAL_APPLIED, VisualCommand.Type.ENV_PROGRESS, VisualCommand.Type.SPELL_GRANTED, VisualCommand.Type.SPELL_UNLOCKED, VisualCommand.Type.SPELL_FIZZLED, VisualCommand.Type.GAME_OVER:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)

		_:
			VisualStateApplier.apply_command_to_state(v_state, cmd)
			_sync_views(v_state)


func _get_slot(is_player: bool, slot_index: int) -> BoardSlot:
	if board_view == null or not is_instance_valid(board_view):
		return null
	var list: Array[BoardSlot] = board_view.player_slots if is_player else board_view.enemy_slots
	if slot_index >= 0 and slot_index < list.size():
		return list[slot_index]
	return null


func _find_slot_by_unit_id(unit_id: int) -> BoardSlot:
	if unit_id < 0 or board_view == null or not is_instance_valid(board_view):
		return null
	for s: BoardSlot in board_view.player_slots:
		if s != null and s.unit != null and s.unit.instance_id == unit_id:
			return s
	for s: BoardSlot in board_view.enemy_slots:
		if s != null and s.unit != null and s.unit.instance_id == unit_id:
			return s
	return null


func _kill_active_tweens() -> void:
	for tw: Tween in _active_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_active_tweens.clear()


func _await_tween(tw: Tween) -> void:
	if tw == null:
		return
	_active_tweens.append(tw)
	await tw.finished
	_active_tweens.erase(tw)


func _wait_step(mult: float = 1.0) -> void:
	var wait_time: float = step_delay * mult
	if wait_time <= 0.0 or not is_inside_tree():
		return
	var tw: Tween = create_tween()
	tw.tween_interval(wait_time)
	await _await_tween(tw)


func _pulse_control(ctrl: Control, offset: Vector2) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return
	ctrl.offset_transform_enabled = true
	var dur: float = maxf(0.06, step_delay * 0.45)
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "offset_transform_position", offset, dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2.ZERO, dur)
	await _await_tween(tw)


func _shake_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return
	ctrl.offset_transform_enabled = true
	var dur: float = maxf(0.04, step_delay * 0.25)
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "offset_transform_position", Vector2(-7.0, 0.0), dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2(7.0, 0.0), dur)
	tw.tween_property(ctrl, "offset_transform_position", Vector2.ZERO, dur)
	await _await_tween(tw)


func _fade_out_slot(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not is_inside_tree():
		return
	var dur: float = maxf(0.08, step_delay * 0.5)
	var tw: Tween = create_tween()
	tw.tween_property(ctrl, "modulate:a", 0.0, dur)
	await _await_tween(tw)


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
			if cmd.env_remaining_override >= 0 and cmd.affected_ids.is_empty() and not cmd.has_unit_stat_delta():
				return ""
			var z_tick: ZoneEffect = GameData.get_environment(cmd.tag)
			var z_tick_name: String = tr(z_tick.name_key) if z_tick != null else cmd.tag
			return _format_safe_2("LOG_ENV_TICKED", z_tick_name, cmd.value)
		VisualCommand.Type.ENV_EXPIRED:
			var z_exp: ZoneEffect = GameData.get_environment(cmd.tag)
			var z_exp_name: String = tr(z_exp.name_key) if z_exp != null else cmd.tag
			return _format_safe_1("LOG_ENV_EXPIRED", z_exp_name)
		VisualCommand.Type.ENV_HALF_CLEANSED:
			var z_cln: ZoneEffect = GameData.get_environment(cmd.tag)
			var z_cln_name: String = tr(z_cln.name_key) if z_cln != null else cmd.tag
			return _format_safe_1("LOG_ENV_HALF_CLEANSED", z_cln_name)
		VisualCommand.Type.DECK_RESHUFFLED:
			var r_key: String = "LOG_RESHUFFLE_P" if cmd.is_player else "LOG_RESHUFFLE_E"
			return _format_safe_0(r_key)
		VisualCommand.Type.CARD_BURNED:
			return _format_safe_0("LOG_CARD_BURNED")
		VisualCommand.Type.MANA_CHANGED, VisualCommand.Type.ENV_PROGRESS, VisualCommand.Type.DAMAGE_DEALT, VisualCommand.Type.SPELL_GRANTED, VisualCommand.Type.SPELL_UNLOCKED, VisualCommand.Type.SPELL_FIZZLED, VisualCommand.Type.GAME_OVER:
			# Тихий пропуск служебных и уже отражённых другими строками событий.
			return ""
		_:
			return ""


func _resolve_unit_name(state: BattleState, unit_id: int) -> String:
	var u: CardInstance = state.find_unit_by_id(unit_id)
	if u != null and u.creature_def != null:
		return tr(u.creature_def.name_key)
	return "?"
