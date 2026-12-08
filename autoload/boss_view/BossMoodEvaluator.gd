class_name BossMoodEvaluator
extends RefCounted


static func evaluate(state: BattleState) -> void:
	if state == null:
		return

	var panic_threshold: int = maxi(1, ceili(float(state.enemy_max_hp) * 0.3))
	if state.enemy_hp <= panic_threshold:
		EventBus.boss_mood_changed.emit("PANIC", "REASON_PANIC")
		return

	if state.player_prepared_env != null:
		var left: int = state.player_prepared_env.target_count - state.player_prepared_env.current_progress
		var warn_threshold: int = maxi(3, ceili(float(state.player_prepared_env.target_count) * 0.3))
		if state.player_prepared_env.is_ready_to_activate() or left <= warn_threshold:
			EventBus.boss_mood_changed.emit("NERVOUS", "REASON_NERVOUS")
			return

	for unit in state.enemy_board:
		if unit != null and unit.can_cast_bound_spell(state.enemy_mana):
			EventBus.boss_mood_changed.emit("AGGRESSIVE", "REASON_AGGRESSIVE")
			return

	for card in state.enemy_hand:
		if card.current_mana_cost >= 4:
			EventBus.boss_mood_changed.emit("SMUG", "REASON_SMUG")
			return

	EventBus.boss_mood_changed.emit("CALM", "REASON_CALM")
