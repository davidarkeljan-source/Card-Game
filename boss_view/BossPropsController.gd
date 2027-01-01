class_name BossPropsController
extends Node

signal props_changed

var _props_layer: Control = null
var _lighting_layer: Control = null
var _events_layer: Control = null
var _room_darkness_rect: ColorRect = null
var _room_darkness_tex: TextureRect = null
var _sfx_player: AudioStreamPlayer = null
var _projection: TableProjectionController = null

var _config: BossSceneConfig = null
var _boss: BossDefinition = null
var _state: BattleState = null

var _prop_runtime: Dictionary = {}
var _event_runtime: Dictionary = {}
var _darkness_tween: Tween = null
var _table_tween: Tween = null
var _blend_material_cache: Dictionary = {}


func setup(
	props_layer: Control,
	lighting_layer: Control,
	events_layer: Control,
	room_darkness_rect: ColorRect,
	room_darkness_tex: TextureRect,
	sfx_player: AudioStreamPlayer,
	projection: TableProjectionController
) -> void:
	_props_layer = props_layer
	_lighting_layer = lighting_layer
	_events_layer = events_layer
	_room_darkness_rect = room_darkness_rect
	_room_darkness_tex = room_darkness_tex
	_sfx_player = sfx_player
	_projection = projection


func _exit_tree() -> void:
	_kill_all_tweens_and_timers()


func get_prop_runtime() -> Dictionary:
	return _prop_runtime


func set_battle_state(state: BattleState) -> void:
	_state = state


func apply_config(config: BossSceneConfig, boss: BossDefinition, state: BattleState) -> void:
	clear()
	_config = config
	_boss = boss
	_state = state
	if _config == null:
		return
	for prop in _config.props:
		if prop != null:
			_build_prop(prop)
	for ev in _config.periodic_events:
		if ev != null:
			_build_periodic_event(ev)
	props_changed.emit()


func clear() -> void:
	_kill_all_tweens_and_timers()
	for key in _prop_runtime.keys():
		var pdata: Dictionary = _prop_runtime[key]
		var l: Node = pdata.get("light", null) as Node
		if l != null and is_instance_valid(l):
			l.queue_free()
	if _props_layer != null:
		for c in _props_layer.get_children():
			c.queue_free()
	if _events_layer != null:
		for c in _events_layer.get_children():
			c.queue_free()
	_prop_runtime.clear()
	_event_runtime.clear()
	if _projection != null:
		_projection.reset_flash()
	props_changed.emit()


func get_cached_blend_material(blend_mode: CanvasItemMaterial.BlendMode) -> CanvasItemMaterial:
	var key: int = int(blend_mode)
	if _blend_material_cache.has(key):
		return _blend_material_cache[key] as CanvasItemMaterial
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = blend_mode
	_blend_material_cache[key] = mat
	return mat


func tick(delta: float, is_scene_visible: bool) -> void:
	if not is_scene_visible:
		return
	for prop_id in _prop_runtime.keys():
		var data: Dictionary = _prop_runtime[prop_id]
		var cfg: ScenePropConfig = data["config"] as ScenePropConfig
		var st: PropStateConfig = cfg.get_state(str(data["state_id"]))
		if st == null:
			continue
		if st.frames.size() > 1 and st.fps > 0.0:
			var t: float = float(data["frame_timer"]) + delta
			var frame_len: float = 1.0 / st.fps
			if t >= frame_len:
				t -= frame_len
				var next_i: int = int(data["frame_idx"]) + 1
				if next_i >= st.frames.size():
					next_i = 0 if st.loop else st.frames.size() - 1
				data["frame_idx"] = next_i
				(data["anim"] as TextureRect).texture = st.frames[next_i]
			data["frame_timer"] = t
		if st.flicker_enabled:
			var light_rect: TextureRect = data["light"] as TextureRect
			var base_a: float = float(data["base_light_alpha"])
			var phase: float = float(data["flicker_phase"]) + delta * 6.5
			data["flicker_phase"] = phase
			if base_a > 0.01:
				light_rect.modulate.a = clampf(base_a + sin(phase) * st.flicker_strength + cos(phase * 2.3) * (st.flicker_strength * 0.4), 0.0, 1.0)

	for ev_id in _event_runtime.keys():
		var data: Dictionary = _event_runtime[ev_id]
		var ev: PeriodicEventConfig = data["config"] as PeriodicEventConfig
		var rem: float = float(data["timer"]) - delta
		if rem <= 0.0:
			data["timer"] = randf_range(ev.min_interval_sec, maxf(ev.min_interval_sec, ev.max_interval_sec))
			trigger_event(ev_id)
		else:
			data["timer"] = rem


func handle_debug_key(keycode: Key) -> bool:
	var triggered: bool = false
	for ev_id in _event_runtime.keys():
		var ev: PeriodicEventConfig = (_event_runtime[ev_id] as Dictionary)["config"] as PeriodicEventConfig
		if ev != null and keycode == ev.debug_key:
			trigger_event(ev_id)
			triggered = true
	return triggered


func trigger_event(event_id: String) -> void:
	if not _event_runtime.has(event_id):
		return
	var data: Dictionary = _event_runtime[event_id]
	var ev: PeriodicEventConfig = data["config"] as PeriodicEventConfig
	var light_rect: TextureRect = data["light"] as TextureRect

	_kill_tween(data.get("flash_tween", null) as Tween)
	data["flash_tween"] = null
	if light_rect != null and light_rect.texture != null and is_inside_tree():
		var peak_a: float = ev.flash_modulate.a
		var tw := create_tween()
		tw.tween_property(light_rect, "modulate:a", peak_a, 0.06)
		tw.tween_property(light_rect, "modulate:a", peak_a * 0.15, 0.07)
		tw.tween_property(light_rect, "modulate:a", peak_a * 0.85, 0.05)
		tw.tween_property(light_rect, "modulate:a", 0.0, 0.42)
		data["flash_tween"] = tw

	_kill_tween(data.get("table_flash_tween", null) as Tween)
	data["table_flash_tween"] = null
	if _projection != null and is_inside_tree():
		var ft := create_tween()
		ft.tween_method(
			func(a: float) -> void: _projection.set_flash_alpha(a),
			_projection.get_flash_alpha(),
			ev.table_flash_strength,
			0.06
		)
		ft.tween_method(
			func(a: float) -> void: _projection.set_flash_alpha(a),
			ev.table_flash_strength,
			0.0,
			0.45
		)
		data["table_flash_tween"] = ft

	var sfx_timer: Timer = data.get("sfx_timer", null) as Timer
	if sfx_timer != null and is_instance_valid(sfx_timer):
		sfx_timer.stop()
	data["pending_sfx"] = null
	if not ev.sfx_variants.is_empty():
		var chosen: AudioStream = ev.sfx_variants[randi() % ev.sfx_variants.size()]
		if chosen != null:
			if ev.sfx_delay_sec > 0.0 and sfx_timer != null and is_instance_valid(sfx_timer):
				data["pending_sfx"] = chosen
				sfx_timer.start(ev.sfx_delay_sec)
			elif is_inside_tree() and _sfx_player != null:
				_sfx_player.stream = chosen
				_sfx_player.play()


func _build_prop(cfg: ScenePropConfig) -> void:
	var root := Control.new()
	root.name = "Prop_" + cfg.id
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = cfg.z_offset
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_props_layer.add_child(root)

	var body_rect: TextureRect = _make_fullscreen_tex_rect() if cfg.fullscreen_aligned else TextureRect.new()
	body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not cfg.fullscreen_aligned:
		body_rect.position = cfg.position
		body_rect.scale = cfg.scale
	root.add_child(body_rect)

	var anim_rect: TextureRect = _make_fullscreen_tex_rect() if cfg.fullscreen_aligned else TextureRect.new()
	anim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not cfg.fullscreen_aligned:
		anim_rect.position = cfg.position
		anim_rect.scale = cfg.scale
	root.add_child(anim_rect)

	var light_rect: TextureRect = _make_fullscreen_tex_rect()
	light_rect.visible = false
	_lighting_layer.add_child(light_rect)

	var hit_btn: Control = null
	if cfg.is_interactive:
		hit_btn = Control.new()
		hit_btn.name = "HitBtn_" + cfg.id
		hit_btn.position = cfg.hit_rect.position
		hit_btn.size = cfg.hit_rect.size
		hit_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit_btn.gui_input.connect(_on_prop_hit_gui_input.bind(cfg.id, hit_btn))
		root.add_child(hit_btn)

	var saved_state_id: String = cfg.default_state
	if _state != null and _boss != null:
		var boss_dict: Dictionary = _state.prop_states.get(_boss.id, {})
		if boss_dict.has(cfg.id):
			saved_state_id = str(boss_dict[cfg.id])

	_prop_runtime[cfg.id] = {
		"config": cfg,
		"body": body_rect,
		"anim": anim_rect,
		"light": light_rect,
		"hit_btn": hit_btn,
		"state_id": saved_state_id,
		"frame_idx": 0,
		"frame_timer": 0.0,
		"flicker_phase": randf() * TAU,
		"light_tween": null,
		"base_light_alpha": 0.0
	}
	_apply_prop_state(cfg.id, saved_state_id, true)


func _on_prop_hit_gui_input(event: InputEvent, prop_id: String, hit_btn: Control) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_toggle_prop(prop_id)
			if hit_btn != null:
				hit_btn.accept_event()


func _toggle_prop(prop_id: String) -> void:
	if not _prop_runtime.has(prop_id):
		return
	var data: Dictionary = _prop_runtime[prop_id]
	var cfg: ScenePropConfig = data["config"] as ScenePropConfig
	var next_id: String = cfg.get_next_state_id(str(data["state_id"]))
	if _state != null and _boss != null:
		if not _state.prop_states.has(_boss.id):
			_state.prop_states[_boss.id] = {}
		(_state.prop_states[_boss.id] as Dictionary)[prop_id] = next_id
	_apply_prop_state(prop_id, next_id, false)


func _apply_prop_state(prop_id: String, state_id: String, instant: bool) -> void:
	if not _prop_runtime.has(prop_id):
		return
	var data: Dictionary = _prop_runtime[prop_id]
	var cfg: ScenePropConfig = data["config"] as ScenePropConfig
	var st: PropStateConfig = cfg.get_state(state_id)
	if st == null:
		return

	data["state_id"] = st.state_id
	data["frame_idx"] = 0
	data["frame_timer"] = 0.0

	var body_rect: TextureRect = data["body"] as TextureRect
	body_rect.texture = st.body_texture
	body_rect.visible = st.body_texture != null

	var anim_rect: TextureRect = data["anim"] as TextureRect
	if not st.frames.is_empty():
		anim_rect.texture = st.frames[0]
		anim_rect.visible = true
	else:
		anim_rect.texture = null
		anim_rect.visible = false

	if not instant and st.click_sfx != null and _sfx_player != null:
		_sfx_player.stream = st.click_sfx
		_sfx_player.play()

	var light_rect: TextureRect = data["light"] as TextureRect
	if st.lighting_texture != null:
		light_rect.texture = st.lighting_texture
		light_rect.visible = true
		light_rect.material = get_cached_blend_material(st.lighting_blend_mode)
		var target_a: float = st.lighting_modulate.a
		data["base_light_alpha"] = target_a
		light_rect.modulate = Color(st.lighting_modulate.r, st.lighting_modulate.g, st.lighting_modulate.b, target_a if instant else light_rect.modulate.a)
		if not instant and is_inside_tree():
			_kill_tween(data["light_tween"] as Tween)
			var tw := create_tween()
			tw.tween_property(light_rect, "modulate:a", target_a, st.transition_duration)
			data["light_tween"] = tw
	else:
		data["base_light_alpha"] = 0.0
		if instant or not is_inside_tree():
			light_rect.modulate.a = 0.0
			light_rect.visible = false
		else:
			_kill_tween(data["light_tween"] as Tween)
			var tw := create_tween()
			tw.tween_property(light_rect, "modulate:a", 0.0, st.transition_duration)
			data["light_tween"] = tw

	if st.affects_room_darkness and _config != null:
		var dark_a: float = clampf(st.darkness_alpha, 0.0, 1.0)
		var target_dark := Color(_config.room_darkness_color.r, _config.room_darkness_color.g, _config.room_darkness_color.b, dark_a * _config.room_darkness_color.a)
		var target_table: Color = _config.table_dark_tint if dark_a > 0.25 else _config.table_lit_tint
		if instant or not is_inside_tree():
			_room_darkness_rect.color = target_dark
			_room_darkness_tex.modulate.a = dark_a
			if _projection != null:
				_projection.set_base_tint(target_table)
		else:
			_kill_tween(_darkness_tween)
			_darkness_tween = create_tween().set_parallel(true)
			_darkness_tween.tween_property(_room_darkness_rect, "color", target_dark, st.transition_duration)
			_darkness_tween.tween_property(_room_darkness_tex, "modulate:a", dark_a, st.transition_duration)
			_kill_tween(_table_tween)
			if _projection != null:
				_table_tween = create_tween()
				_table_tween.tween_method(
					func(c: Color) -> void: _projection.set_base_tint(c),
					_projection.get_current_tint(),
					target_table,
					st.transition_duration
				)


func _build_periodic_event(ev: PeriodicEventConfig) -> void:
	var light_rect: TextureRect = _make_fullscreen_tex_rect()
	light_rect.texture = ev.flash_texture
	light_rect.visible = ev.flash_texture != null
	light_rect.modulate = Color(ev.flash_modulate.r, ev.flash_modulate.g, ev.flash_modulate.b, 0.0)
	if ev.flash_texture != null:
		light_rect.material = get_cached_blend_material(ev.flash_blend_mode)
	_events_layer.add_child(light_rect)

	var sfx_timer := Timer.new()
	sfx_timer.name = "EventSfxTimer_" + ev.id
	sfx_timer.one_shot = true
	sfx_timer.timeout.connect(_on_event_sfx_timeout.bind(ev.id))
	_events_layer.add_child(sfx_timer)

	_event_runtime[ev.id] = {
		"config": ev,
		"light": light_rect,
		"timer": randf_range(ev.min_interval_sec, maxf(ev.min_interval_sec, ev.max_interval_sec)),
		"flash_tween": null,
		"table_flash_tween": null,
		"sfx_timer": sfx_timer,
		"pending_sfx": null
	}


func _on_event_sfx_timeout(event_id: String) -> void:
	if not _event_runtime.has(event_id) or not is_inside_tree() or _sfx_player == null:
		return
	var data: Dictionary = _event_runtime[event_id]
	var chosen: AudioStream = data.get("pending_sfx", null) as AudioStream
	data["pending_sfx"] = null
	if chosen != null:
		_sfx_player.stream = chosen
		_sfx_player.play()


func _kill_all_tweens_and_timers() -> void:
	_kill_tween(_darkness_tween)
	_darkness_tween = null
	_kill_tween(_table_tween)
	_table_tween = null
	for key in _prop_runtime.keys():
		var pdata: Dictionary = _prop_runtime[key]
		_kill_tween(pdata.get("light_tween", null) as Tween)
		pdata["light_tween"] = null
	for ev_key in _event_runtime.keys():
		var edata: Dictionary = _event_runtime[ev_key]
		_kill_tween(edata.get("flash_tween", null) as Tween)
		edata["flash_tween"] = null
		_kill_tween(edata.get("table_flash_tween", null) as Tween)
		edata["table_flash_tween"] = null
		var stimer: Timer = edata.get("sfx_timer", null) as Timer
		if stimer != null and is_instance_valid(stimer):
			stimer.stop()


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()


func _make_fullscreen_tex_rect() -> TextureRect:
	var tr_node := TextureRect.new()
	tr_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr_node
