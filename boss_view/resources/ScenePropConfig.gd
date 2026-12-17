class_name ScenePropConfig
extends Resource

@export var id: String = "prop"
@export var position: Vector2 = Vector2.ZERO
@export var scale: Vector2 = Vector2.ONE
@export var z_offset: int = 0
@export var fullscreen_aligned: bool = true
@export var hit_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(120.0, 160.0))
@export var is_interactive: bool = true
@export var default_state: String = "lit"
@export var states: Array[PropStateConfig] = []


func get_state(state_id: String) -> PropStateConfig:
	for s in states:
		if s != null and s.state_id == state_id:
			return s
	return states[0] if not states.is_empty() else null


func get_next_state_id(current_id: String) -> String:
	if states.is_empty():
		return current_id
	for i in range(states.size()):
		if states[i] != null and states[i].state_id == current_id:
			var next_idx: int = (i + 1) % states.size()
			return states[next_idx].state_id if states[next_idx] != null else current_id
	return states[0].state_id if states[0] != null else current_id
