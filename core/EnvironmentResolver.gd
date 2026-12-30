class_name EnvironmentResolver
extends RefCounted

## Статический модуль логики Алтаря и тиков карт окружения без собственного состояния.
## Все изменения состояния пишутся в BattleState и commands (VisualCommand).


static func activate_prepared_environment(state: BattleState, commands: Array[VisualCommand], for_player: bool) -> bool:
	if state.game_over or state.is_player_turn != for_player:
		return false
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

	commands.append(
		VisualCommand.make(VisualCommand.Type.ENV_ACTIVATED, for_player, -1, -1, -1, env_copy.remaining_turns, env_copy.id)
		.with_env_snapshot(env_copy.remaining_turns, 0, int(env_copy.replace_mode))
	)
	return true


static func process_environment_turn(state: BattleState, commands: Array[VisualCommand], for_player: bool, run_death_reaper_cb: Callable) -> void:
	var target_half_env: ZoneEffect = state.enemy_half_env if for_player else state.player_half_env
	var target_board: Array[CardInstance] = state.enemy_board if for_player else state.player_board
	var own_half_env: ZoneEffect = state.player_half_env if for_player else state.enemy_half_env
	var own_board: Array[CardInstance] = state.player_board if for_player else state.enemy_board

	if target_half_env != null and target_half_env.owner_is_player == for_player:
		var dmg: int = maxi(1, target_half_env.power)
		var damaged_ids: Array[int] = []
		for u: CardInstance in target_board:
			if u != null and u.current_health > 0 and not u.is_dormant():
				damaged_ids.append(u.instance_id)
				AbilityResolver.deal_damage_to_unit(state, commands, null, u, dmg, for_player, true)
		if not damaged_ids.is_empty():
			commands.append(
				VisualCommand.make(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, dmg, target_half_env.id)
				.with_affected_ids(damaged_ids)
			)
		if run_death_reaper_cb.is_valid():
			run_death_reaper_cb.call()

	if own_half_env != null and own_half_env.owner_is_player == for_player:
		var pwr: int = maxi(1, own_half_env.power)
		if own_half_env.effect_id == "ally_heal" or own_half_env.effect_id == "gluttony_feast":
			var healed_ids: Array[int] = []
			for u: CardInstance in own_board:
				if u != null and u.current_health > 0 and not u.is_dormant():
					AbilityResolver.heal_unit(commands, u, pwr, for_player)
					healed_ids.append(u.instance_id)
			if not healed_ids.is_empty():
				commands.append(
					VisualCommand.make(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, pwr, own_half_env.id)
					.with_affected_ids(healed_ids)
				)
		elif own_half_env.effect_id == "ally_buff" or own_half_env.effect_id == "wrath_surge":
			var buffed_ids: Array[int] = []
			for u: CardInstance in own_board:
				if u != null and u.current_health > 0 and not u.is_dormant():
					AbilityResolver.add_stats(u, pwr, pwr)
					buffed_ids.append(u.instance_id)
			if not buffed_ids.is_empty():
				commands.append(
					VisualCommand.make(VisualCommand.Type.ENV_TICKED, for_player, -1, -1, -1, pwr, own_half_env.id)
					.with_affected_ids(buffed_ids)
					.with_unit_deltas(pwr, pwr, pwr)
				)

	if state.player_half_env != null and state.player_half_env.owner_is_player == for_player:
		state.player_half_env.remaining_turns -= 1
		var p_env_id: String = state.player_half_env.id
		if state.player_half_env.remaining_turns <= 0:
			state.player_half_env = null
			commands.append(
				VisualCommand.make(VisualCommand.Type.ENV_EXPIRED, true, -1, -1, -1, 0, p_env_id)
				.with_env_snapshot(0)
			)
		else:
			var p_rem: int = state.player_half_env.remaining_turns
			commands.append(
				VisualCommand.make(VisualCommand.Type.ENV_TICKED, true, -1, -1, -1, p_rem, p_env_id)
				.with_env_snapshot(p_rem)
			)

	if state.enemy_half_env != null and state.enemy_half_env.owner_is_player == for_player:
		state.enemy_half_env.remaining_turns -= 1
		var e_env_id: String = state.enemy_half_env.id
		if state.enemy_half_env.remaining_turns <= 0:
			state.enemy_half_env = null
			commands.append(
				VisualCommand.make(VisualCommand.Type.ENV_EXPIRED, false, -1, -1, -1, 0, e_env_id)
				.with_env_snapshot(0)
			)
		else:
			var e_rem: int = state.enemy_half_env.remaining_turns
			commands.append(
				VisualCommand.make(VisualCommand.Type.ENV_TICKED, false, -1, -1, -1, e_rem, e_env_id)
				.with_env_snapshot(e_rem)
			)

	advance_progress(state, commands, for_player, ZoneEffect.ConditionType.TURNS_PASSED, 1)


static func advance_progress(state: BattleState, commands: Array[VisualCommand], for_player: bool, cond_type: ZoneEffect.ConditionType, amount: int) -> void:
	if amount <= 0 or not state.can_accumulate_env_progress(for_player):
		return
	var prep: ZoneEffect = state.player_prepared_env if for_player else state.enemy_prepared_env
	if prep != null and prep.condition_type == cond_type:
		prep.register_progress(amount)
		commands.append(
			VisualCommand.make(VisualCommand.Type.ENV_PROGRESS, for_player, -1, -1, -1, prep.current_progress, prep.id)
			.with_env_snapshot(-1, prep.current_progress)
		)


static func on_damage_to_enemy_units(state: BattleState, commands: Array[VisualCommand], attacker_is_player: bool, amount: int) -> void:
	advance_progress(state, commands, attacker_is_player, ZoneEffect.ConditionType.DAMAGE_TO_ENEMY_UNITS, amount)


static func on_unit_killed(state: BattleState, commands: Array[VisualCommand], killer_is_player: bool) -> void:
	advance_progress(state, commands, killer_is_player, ZoneEffect.ConditionType.ENEMY_KILLS, 1)
