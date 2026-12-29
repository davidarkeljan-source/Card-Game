extends Node

signal toggle_boss_view_requested(show_boss: bool)
signal boss_mood_changed(mood_id: String, reason: String)
signal battle_log_message(text: String)
signal battle_event_triggered(event_id: String)
signal character_lore_updated(character_id: String)
