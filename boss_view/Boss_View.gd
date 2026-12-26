class_name BossView
extends Control

const BASE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const HAND_FAN_INITIAL_POOL: int = 8

const DIALOGIC_TO_MOOD: Dictionary = {
	"DEFAULT": "CALM",
	"CALM": "CALM",
	"AGGRESIVE": "AGGRESSIVE",
	"AGGRESSIVE": "AGGRESSIVE",
	"NERVOUS": "NERVOUS",
	"PANIC": "PANIC",
	"SMUG": "SMUG"
}

@export_group("Debug")
@export var debug_show_hit_rects: bool = false:
	set(value):
		debug_show_hit_rects = value
		if _debug_overlay != null:
			_debug_overlay.set_enabled(debug_show_hit_rects)
@export var debug_hit_rects_key: Key = KEY_F3

var current_boss: BossDefinition = null
var current_config: BossSceneConfig = null
var current_state: BattleState = null
var current_mood_id: String = "CALM"
var is_dialogue_active: bool = false
var table_morph: float = 1.0:
	set(value):
		var clamped: float = clampf(value, 0.0, 1.0)
		if is_equal_approx(table_morph, clamped):
			return
		table_morph = clamped
		_projection.set_morph(clamped)
		if is_node_ready() and visible:
			sync_table_projection()

var _projection: TableProjectionController = TableProjectionController.new()

# Логическая сцена 1920x1080 (cover-масштабирование) и её слои
var _scene_stage: Control
var _bg_rect: TextureRect
var _boss_rig: Control
var _boss_body_rect: TextureRect
var _boss_emotion_rect: TextureRect
var _table_perspective_rect: TextureRect
var _props_layer: Control
var _lighting_layer: Control
var _room_darkness_rect: ColorRect
var _room_darkness_tex: TextureRect
var _ambient_light_rect: TextureRect
var _events_layer: Control
var _board_overlay: Control
var _hand_fan_root: Control
var _debug_overlay: BossDebugOverlay = null
var _placeholder_label: Label

# HUD и попап на отдельных CanvasLayer (не затемняются и не засвечиваются)
var _hud_layer: CanvasLayer
var title_label: Label
var mood_label: Label
var reason_label: Label
var stats_label: Label
var back_btn: Button
var _inspect_layer: CanvasLayer
var _inspect_popup: CardInspectPopup

# Аудио
var _ambient_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer

# Рантайм-состояние пропов, событий и пула карт руки босса
var _prop_runtime: Dictionary = {}
var _event_runtime: Dictionary = {}
var _fan_pool: Array[PanelContainer] = []
var _active_fan_count: int = 0
var _fan_card_style: StyleBoxFlat = null
var _darkness_tween: Tween = null
var _table_tween: Tween = null
var _float_time: float = 0.0
var _blend_material_cache: Dictionary = {}


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_scene_layers()
	update_scene_layout()
	if not EventBus.boss_mood_changed.is_connected(_on_mood_changed):
		EventBus.boss_mood_changed.connect(_on_mood_changed)
	if Dialogic != null and Dialogic.has_signal("signal_event"):
		if not Dialogic.signal_event.is_connected(_on_dialogic_signal_event):
			Dialogic.signal_event.connect(_on_dialogic_signal_event)
	if Dialogic != null and Dialogic.has_signal("timeline_started"):
		if not Dialogic.timeline_started.is_connected(_on_dialogic_started):
			Dialogic.timeline_started.connect(_on_dialogic_started)
	set_process(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		update_scene_layout()
		_projection.mark_dirty()
		sync_table_projection()


func set_board_source(p_board_view: BoardView, p_texture: Texture2D) -> void:
	_projection.set_board_source(p_board_view, p_texture)
	sync_table_projection()


func update_scene_layout() -> void:
	if _scene_stage == null:
		return
	var view_size: Vector2 = size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		view_size = get_viewport_rect().size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		view_size = BASE_SIZE
	var cover_scale: float = maxf(view_size.x / BASE_SIZE.x, view_size.y / BASE_SIZE.y)
	_scene_stage.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_scene_stage.pivot_offset = Vector2.ZERO
	_scene_stage.size = BASE_SIZE
	_scene_stage.scale = Vector2(cover_scale, cover_scale)
	_scene_stage.position = (view_size - BASE_SIZE * cover_scale) * 0.5


func sync_table_projection() -> void:
	if _projection.sync() and _debug_overlay != null:
		_debug_overlay.set_quad_points(_projection.get_quad_points(), table_morph)


func _on_debug_quad_corner_changed(index: int, normalized_pos: Vector2) -> void:
	if _projection.set_debug_quad_corner(index, normalized_pos):
		sync_table_projection()


func _build_scene_layers() -> void:
	_scene_stage = Control.new()
	_scene_stage.name = "SceneStage"
	_scene_stage.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_scene_stage.size = BASE_SIZE
	_scene_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scene_stage)

	# 1. Фон комнаты
	_bg_rect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	_scene_stage.add_child(_bg_rect)

	# 2. Персонаж босса
	_boss_rig = Control.new()
	_boss_rig.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_rig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_boss_rig)

	_boss_body_rect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	_boss_rig.add_child(_boss_body_rect)

	_boss_emotion_rect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	_boss_rig.add_child(_boss_emotion_rect)

	# 3. Освещение комнаты и объектов (позади проекции стола; сам стол получает оттенок через uniform table_tint)
	_lighting_layer = Control.new()
	_lighting_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lighting_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_lighting_layer)

	_room_darkness_rect = ColorRect.new()
	_room_darkness_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room_darkness_rect.color = Color(0.03, 0.04, 0.09, 0.0)
	_room_darkness_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lighting_layer.add_child(_room_darkness_rect)

	_room_darkness_tex = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	_room_darkness_tex.modulate.a = 0.0
	_lighting_layer.add_child(_room_darkness_tex)

	_ambient_light_rect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	_lighting_layer.add_child(_ambient_light_rect)

	# 4. Периодические события (вспышка молнии позади стола; стол подсвечивается через table_flash_tint)
	_events_layer = Control.new()
	_events_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_events_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_events_layer)

	# 5. Живая перспективная проекция BoardView (стол + ХП босса + индикаторы окружения + все 14 слотов)
	_table_perspective_rect = TextureRect.new()
	_table_perspective_rect.name = "TablePerspectiveView"
	_table_perspective_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_table_perspective_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_table_perspective_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_table_perspective_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_table_perspective_rect.gui_input.connect(_on_table_gui_input)
	_scene_stage.add_child(_table_perspective_rect)
	_projection.attach_view(_table_perspective_rect)

	# 6. Интерактивные и анимированные пропы (поверх стола, чтобы свеча не обрезалась и кликалась первой)
	_props_layer = Control.new()
	_props_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_props_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_props_layer)

	# 7. Парящий веер карт в «руке» босса (с пулингом панелей)
	_board_overlay = Control.new()
	_board_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_board_overlay)

	_hand_fan_root = Control.new()
	_hand_fan_root.position = Vector2(960.0, 560.0)
	_hand_fan_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_overlay.add_child(_hand_fan_root)

	_init_enemy_hand_pool()

	# Отключаемый debug-оверлей (F3): hit_rect пропов, перетаскивание 4 углов трапеции и копирование в буфер
	_debug_overlay = BossDebugOverlay.new()
	_scene_stage.add_child(_debug_overlay)
	_debug_overlay.setup(_prop_runtime)
	_debug_overlay.set_context(current_boss.id if current_boss != null else "", table_morph)
	_debug_overlay.quad_corner_changed.connect(_on_debug_quad_corner_changed)
	_debug_overlay.set_enabled(debug_show_hit_rects)

	# Заглушка (если конфиг сцены не задан)
	_placeholder_label = Label.new()
	_placeholder_label.set_anchors_preset(Control.PRESET_CENTER)
	_placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_label.add_theme_font_size_override("font_size", 24)
	_placeholder_label.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_placeholder_label.visible = false
	_placeholder_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_placeholder_label)

	# 8. Верхний HUD на отдельном CanvasLayer
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 20
	_hud_layer.visible = false
	add_child(_hud_layer)

	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 20.0
	top_panel.offset_right = -20.0
	top_panel.offset_top = 14.0
	top_panel.offset_bottom = 86.0
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tp_style := StyleBoxFlat.new()
	tp_style.bg_color = Color(0.06, 0.06, 0.09, 0.72)
	tp_style.set_corner_radius_all(10)
	tp_style.content_margin_left = 18
	tp_style.content_margin_right = 18
	top_panel.add_theme_stylebox_override("panel", tp_style)
	_hud_layer.add_child(top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 20)
	top_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.add_child(top_hbox)

	var info_vbox := VBoxContainer.new()
	info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(info_vbox)

	title_label = Label.new()
	title_label.text = tr("UI_BOSS_TITLE")
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(title_label)

	mood_label = Label.new()
	mood_label.text = tr("UI_BOSS_MOOD_FMT") % tr("MOOD_CALM")
	mood_label.add_theme_font_size_override("font_size", 16)
	mood_label.modulate = Color(0.86, 0.90, 1.0, 0.92)
	mood_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(mood_label)

	reason_label = Label.new()
	reason_label.text = tr("REASON_CALM")
	reason_label.visible = false
	reason_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_vbox.add_child(reason_label)

	stats_label = Label.new()
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats_label.add_theme_font_size_override("font_size", 18)
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(stats_label)

	back_btn = Button.new()
	back_btn.text = tr("UI_BOSS_BACK")
	back_btn.custom_minimum_size = Vector2(240.0, 48.0)
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.add_theme_font_size_override("font_size", 18)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	back_btn.pressed.connect(func() -> void:
		if Dialogic.current_timeline == null and not is_dialogue_active:
			EventBus.toggle_boss_view_requested.emit(false)
	)
	top_hbox.add_child(back_btn)

	# Попап осмотра карт (вне перспективы и затемнения)
	_inspect_layer = CanvasLayer.new()
	_inspect_layer.layer = 30
	add_child(_inspect_layer)
	_inspect_popup = CardInspectPopup.new()
	_inspect_layer.add_child(_inspect_popup)

	# Аудио
	_ambient_player = AudioStreamPlayer.new()
	add_child(_ambient_player)
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	sync_table_projection()
	if _debug_overlay != null:
		_debug_overlay.refresh()


func _init_enemy_hand_pool() -> void:
	if _fan_card_style == null:
		_fan_card_style = StyleBoxFlat.new()
		_fan_card_style.bg_color = Color(0.22, 0.16, 0.30, 0.96)
		_fan_card_style.border_color = Color(0.84, 0.68, 0.34, 1.0)
		_fan_card_style.set_border_width_all(2)
		_fan_card_style.set_corner_radius_all(6)
	_ensure_enemy_hand_pool_size(HAND_FAN_INITIAL_POOL)


func _ensure_enemy_hand_pool_size(needed: int) -> void:
	while _fan_pool.size() < needed:
		var card := PanelContainer.new()
		card.size = Vector2(68.0, 98.0)
		card.pivot_offset = Vector2(34.0, 98.0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.visible = false
		card.add_theme_stylebox_override("panel", _fan_card_style)
		_hand_fan_root.add_child(card)
		_fan_pool.append(card)


func _on_table_gui_input(event: InputEvent) -> void:
	if is_dialogue_active or Dialogic.current_timeline != null:
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return

	var unit: CardInstance = _projection.pick_unit_at_local_pos(mb.position)
	if unit != null:
		_inspect_popup.show_card_instance(unit)
		_table_perspective_rect.accept_event()


func set_boss(boss: BossDefinition) -> void:
	current_boss = boss
	current_mood_id = "CALM"
	current_config = null
	if current_boss != null and current_boss.scene_config_path != "" and ResourceLoader.exists(current_boss.scene_config_path):
		current_config = load(current_boss.scene_config_path) as BossSceneConfig
	_projection.set_config(current_config)

	if title_label != null:
		if current_boss != null and current_boss.name_key != "":
			var hdr_fmt: String = tr("UI_BOSS_VIEW_HEADER")
			title_label.text = hdr_fmt % tr(current_boss.name_key) if hdr_fmt.contains("%s") else "%s — %s" % [tr("UI_BOSS_TITLE"), tr(current_boss.name_key)]
		else:
			title_label.text = tr("UI_BOSS_TITLE")

	if _debug_overlay != null:
		_debug_overlay.set_context(current_boss.id if current_boss != null else "", table_morph)
	_apply_scene_config()
	_apply_emotion_texture("CALM")


func set_hud_visible(p_visible: bool) -> void:
	if _hud_layer != null:
		_hud_layer.visible = p_visible


func set_dialogue_mode(active: bool) -> void:
	is_dialogue_active = active
	if back_btn != null:
		back_btn.visible = not active
	if active:
		_hide_dialogic_portraits()


func _apply_scene_config() -> void:
	_clear_dynamic_nodes()

	if current_config == null:
		_bg_rect.texture = null
		_boss_body_rect.texture = null
		_ambient_light_rect.texture = null
		_placeholder_label.text = tr("UI_BOSS_TITLE")
		_placeholder_label.visible = true
		if _ambient_player.playing:
			_ambient_player.stop()
		update_scene_layout()
		_projection.mark_dirty()
		sync_table_projection()
		if _debug_overlay != null:
			_debug_overlay.refresh()
		return

	_placeholder_label.visible = false
	_bg_rect.texture = current_config.background_texture

	_boss_rig.position = current_config.boss_position
	_boss_rig.scale = current_config.boss_scale
	_boss_body_rect.texture = current_config.boss_base_body
	_boss_body_rect.visible = current_config.boss_base_body != null

	_room_darkness_rect.color = Color(current_config.room_darkness_color.r, current_config.room_darkness_color.g, current_config.room_darkness_color.b, 0.0)
	_room_darkness_tex.texture = current_config.room_darkness_texture
	_room_darkness_tex.visible = current_config.room_darkness_texture != null

	_ambient_light_rect.texture = current_config.ambient_light_texture
	_ambient_light_rect.visible = current_config.ambient_light_texture != null
	if current_config.ambient_light_texture != null:
		_ambient_light_rect.material = _get_cached_blend_material(current_config.ambient_light_blend_mode)
		_ambient_light_rect.modulate = Color(1.0, 1.0, 1.0, current_config.ambient_light_alpha)

	_hand_fan_root.position = current_config.hand_anchor

	if current_config.ambient_sound != null:
		if _ambient_player.stream != current_config.ambient_sound or not _ambient_player.playing:
			_ambient_player.stream = current_config.ambient_sound
			_ambient_player.volume_db = current_config.ambient_volume_db
			_ambient_player.play()
	else:
		_ambient_player.stop()

	for prop in current_config.props:
		if prop == null:
			continue
		_build_prop(prop)

	for ev in current_config.periodic_events:
		if ev == null:
			continue
		_build_periodic_event(ev)

	update_scene_layout()
	_projection.mark_dirty()
	sync_table_projection()
	if _debug_overlay != null:
		_debug_overlay.refresh()


func _clear_dynamic_nodes() -> void:
	if _darkness_tween != null and _darkness_tween.is_valid():
		_darkness_tween.kill()
		_darkness_tween = null
	if _table_tween != null and _table_tween.is_valid():
		_table_tween.kill()
		_table_tween = null
	for key in _prop_runtime.keys():
		var pdata: Dictionary = _prop_runtime[key]
		var ptw: Tween = pdata.get("light_tween", null) as Tween
		if ptw != null and ptw.is_valid():
			ptw.kill()
		var l: Node = pdata.get("light", null) as Node
		if l != null:
			l.queue_free()
	for ev_key in _event_runtime.keys():
		var edata: Dictionary = _event_runtime[ev_key]
		var ftw: Tween = edata.get("flash_tween", null) as Tween
		if ftw != null and ftw.is_valid():
			ftw.kill()
		var tftw: Tween = edata.get("table_flash_tween", null) as Tween
		if tftw != null and tftw.is_valid():
			tftw.kill()
		var stimer: Timer = edata.get("sfx_timer", null) as Timer
		if stimer != null and is_instance_valid(stimer):
			stimer.stop()
	for c in _props_layer.get_children():
		c.queue_free()
	for c in _events_layer.get_children():
		c.queue_free()
	_prop_runtime.clear()
	_event_runtime.clear()
	_projection.reset_flash()
	if _debug_overlay != null:
		_debug_overlay.refresh()


func _build_prop(cfg: ScenePropConfig) -> void:
	var root := Control.new()
	root.name = "Prop_" + cfg.id
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.z_index = cfg.z_offset
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_props_layer.add_child(root)

	var body_rect: TextureRect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE) if cfg.fullscreen_aligned else TextureRect.new()
	body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not cfg.fullscreen_aligned:
		body_rect.position = cfg.position
		body_rect.scale = cfg.scale
	root.add_child(body_rect)

	var anim_rect: TextureRect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE) if cfg.fullscreen_aligned else TextureRect.new()
	anim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not cfg.fullscreen_aligned:
		anim_rect.position = cfg.position
		anim_rect.scale = cfg.scale
	root.add_child(anim_rect)

	var light_rect: TextureRect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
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
	if current_state != null and current_boss != null:
		var boss_dict: Dictionary = current_state.prop_states.get(current_boss.id, {})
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
	if _debug_overlay != null:
		_debug_overlay.refresh()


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
	if current_state != null and current_boss != null:
		if not current_state.prop_states.has(current_boss.id):
			current_state.prop_states[current_boss.id] = {}
		(current_state.prop_states[current_boss.id] as Dictionary)[prop_id] = next_id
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

	if not instant and st.click_sfx != null:
		_sfx_player.stream = st.click_sfx
		_sfx_player.play()

	var light_rect: TextureRect = data["light"] as TextureRect
	if st.lighting_texture != null:
		light_rect.texture = st.lighting_texture
		light_rect.visible = true
		light_rect.material = _get_cached_blend_material(st.lighting_blend_mode)
		var target_a: float = st.lighting_modulate.a
		data["base_light_alpha"] = target_a
		light_rect.modulate = Color(st.lighting_modulate.r, st.lighting_modulate.g, st.lighting_modulate.b, target_a if instant else light_rect.modulate.a)
		if not instant:
			var prev_tw: Tween = data["light_tween"] as Tween
			if prev_tw != null and prev_tw.is_valid():
				prev_tw.kill()
			var tw := create_tween()
			tw.tween_property(light_rect, "modulate:a", target_a, st.transition_duration)
			data["light_tween"] = tw
	else:
		data["base_light_alpha"] = 0.0
		if instant:
			light_rect.modulate.a = 0.0
			light_rect.visible = false
		else:
			var prev_tw: Tween = data["light_tween"] as Tween
			if prev_tw != null and prev_tw.is_valid():
				prev_tw.kill()
			var tw := create_tween()
			tw.tween_property(light_rect, "modulate:a", 0.0, st.transition_duration)
			data["light_tween"] = tw

	if st.affects_room_darkness and current_config != null:
		var dark_a: float = clampf(st.darkness_alpha, 0.0, 1.0)
		var target_dark := Color(current_config.room_darkness_color.r, current_config.room_darkness_color.g, current_config.room_darkness_color.b, dark_a * current_config.room_darkness_color.a)
		var target_table: Color = current_config.table_dark_tint if dark_a > 0.25 else current_config.table_lit_tint
		if instant:
			_room_darkness_rect.color = target_dark
			_room_darkness_tex.modulate.a = dark_a
			_projection.set_base_tint(target_table)
		else:
			if _darkness_tween != null and _darkness_tween.is_valid():
				_darkness_tween.kill()
			_darkness_tween = create_tween().set_parallel(true)
			_darkness_tween.tween_property(_room_darkness_rect, "color", target_dark, st.transition_duration)
			_darkness_tween.tween_property(_room_darkness_tex, "modulate:a", dark_a, st.transition_duration)
			if _table_tween != null and _table_tween.is_valid():
				_table_tween.kill()
			_table_tween = create_tween()
			_table_tween.tween_method(
				func(c: Color) -> void: _projection.set_base_tint(c),
				_projection.get_current_tint(),
				target_table,
				st.transition_duration
			)


func _build_periodic_event(ev: PeriodicEventConfig) -> void:
	var light_rect: TextureRect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	light_rect.texture = ev.flash_texture
	light_rect.visible = ev.flash_texture != null
	light_rect.modulate = Color(ev.flash_modulate.r, ev.flash_modulate.g, ev.flash_modulate.b, 0.0)
	if ev.flash_texture != null:
		light_rect.material = _get_cached_blend_material(ev.flash_blend_mode)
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


func trigger_periodic_event(event_id: String) -> void:
	if not _event_runtime.has(event_id):
		return
	var data: Dictionary = _event_runtime[event_id]
	var ev: PeriodicEventConfig = data["config"] as PeriodicEventConfig
	var light_rect: TextureRect = data["light"] as TextureRect

	var prev_tw: Tween = data.get("flash_tween", null) as Tween
	if prev_tw != null and prev_tw.is_valid():
		prev_tw.kill()
	data["flash_tween"] = null
	if light_rect != null and light_rect.texture != null:
		var peak_a: float = ev.flash_modulate.a
		var tw := create_tween()
		tw.tween_property(light_rect, "modulate:a", peak_a, 0.06)
		tw.tween_property(light_rect, "modulate:a", peak_a * 0.15, 0.07)
		tw.tween_property(light_rect, "modulate:a", peak_a * 0.85, 0.05)
		tw.tween_property(light_rect, "modulate:a", 0.0, 0.42)
		data["flash_tween"] = tw

	var prev_ft: Tween = data.get("table_flash_tween", null) as Tween
	if prev_ft != null and prev_ft.is_valid():
		prev_ft.kill()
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
			elif is_inside_tree():
				_sfx_player.stream = chosen
				_sfx_player.play()


func _on_event_sfx_timeout(event_id: String) -> void:
	if not _event_runtime.has(event_id) or not is_inside_tree():
		return
	var data: Dictionary = _event_runtime[event_id]
	var chosen: AudioStream = data.get("pending_sfx", null) as AudioStream
	data["pending_sfx"] = null
	if chosen != null:
		_sfx_player.stream = chosen
		_sfx_player.play()


func _process(delta: float) -> void:
	_float_time += delta

	if visible and _projection.sync_if_dirty() and _debug_overlay != null:
		_debug_overlay.set_quad_points(_projection.get_quad_points(), table_morph)

	if _debug_overlay != null and _debug_overlay.debug_enabled != debug_show_hit_rects:
		_debug_overlay.set_enabled(debug_show_hit_rects)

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

	if visible:
		for ev_id in _event_runtime.keys():
			var data: Dictionary = _event_runtime[ev_id]
			var ev: PeriodicEventConfig = data["config"] as PeriodicEventConfig
			var rem: float = float(data["timer"]) - delta
			if rem <= 0.0:
				data["timer"] = randf_range(ev.min_interval_sec, maxf(ev.min_interval_sec, ev.max_interval_sec))
				trigger_periodic_event(ev_id)
			else:
				data["timer"] = rem

		for i in range(_active_fan_count):
			var c: PanelContainer = _fan_pool[i]
			c.offset_transform_enabled = true
			c.offset_transform_position = Vector2(0.0, sin(_float_time * 2.2 + float(i) * 0.7) * 6.0)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var ek := event as InputEventKey
	if not ek.pressed or ek.echo:
		return
	if ek.keycode == debug_hit_rects_key:
		debug_show_hit_rects = not debug_show_hit_rects
		get_viewport().set_input_as_handled()
		return
	for ev_id in _event_runtime.keys():
		var ev: PeriodicEventConfig = (_event_runtime[ev_id] as Dictionary)["config"] as PeriodicEventConfig
		if ev != null and ek.keycode == ev.debug_key:
			trigger_periodic_event(ev_id)


func refresh_stats(state: BattleState) -> void:
	current_state = state
	if state == null:
		return

	if stats_label != null:
		var fmt_short: String = tr("UI_BOSS_STATS_SHORT")
		if fmt_short != "UI_BOSS_STATS_SHORT" and fmt_short.count("%") == 3:
			stats_label.text = fmt_short % [state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()]
		else:
			stats_label.text = "%d/%d | %d" % [state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()]

	_rebuild_enemy_hand_fan(state.enemy_hand.size())
	_projection.mark_dirty()
	if visible:
		sync_table_projection()


func _rebuild_enemy_hand_fan(card_count: int) -> void:
	var count: int = maxi(0, card_count)
	_ensure_enemy_hand_pool_size(count)
	_active_fan_count = count
	var center: float = float(count - 1) * 0.5
	for i in range(_fan_pool.size()):
		var card: PanelContainer = _fan_pool[i]
		if i < count:
			var t: float = (float(i) - center) / maxf(center, 1.0) if count > 1 else 0.0
			card.position = Vector2(t * minf(260.0, float(count) * 42.0) - 34.0, absf(t) * 18.0 - 49.0)
			card.rotation = deg_to_rad(t * 14.0)
			card.visible = true
		else:
			card.visible = false


func _apply_emotion_texture(mood_id: String) -> void:
	if current_config == null or _boss_emotion_rect == null:
		return
	var norm: String = str(DIALOGIC_TO_MOOD.get(mood_id.to_upper(), mood_id.to_upper()))
	var tex: Texture2D = current_config.emotion_textures.get(norm, null) as Texture2D
	if tex == null:
		tex = current_config.emotion_textures.get("CALM", null) as Texture2D
	_boss_emotion_rect.texture = tex
	_boss_emotion_rect.visible = tex != null


func _on_mood_changed(mood_id: String, reason_key: String) -> void:
	current_mood_id = mood_id
	_apply_emotion_texture(mood_id)
	if mood_label != null:
		mood_label.text = tr("UI_BOSS_MOOD_FMT") % tr("MOOD_" + mood_id)
	if reason_label != null:
		reason_label.text = tr(reason_key)


func _on_dialogic_started() -> void:
	if is_dialogue_active:
		_hide_dialogic_portraits()


func _on_dialogic_signal_event(arg: String) -> void:
	if arg.begins_with("emotion:"):
		var emo: String = arg.get_slice(":", 1).strip_edges()
		_apply_emotion_texture(emo)


func _hide_dialogic_portraits() -> void:
	if Dialogic == null:
		return
	if Dialogic.has_method("get") and Dialogic.get("Portraits") != null:
		var p: Object = Dialogic.get("Portraits")
		if p != null and p.has_method("leave_all_characters"):
			p.call("leave_all_characters", "")


func mark_projection_dirty() -> void:
	_projection.mark_dirty()


func _get_cached_blend_material(blend_mode: CanvasItemMaterial.BlendMode) -> CanvasItemMaterial:
	var key: int = int(blend_mode)
	if _blend_material_cache.has(key):
		return _blend_material_cache[key] as CanvasItemMaterial
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = blend_mode
	_blend_material_cache[key] = mat
	return mat


func _make_fullscreen_tex_rect(mf: Control.MouseFilter) -> TextureRect:
	var tr_node := TextureRect.new()
	tr_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_node.mouse_filter = mf
	return tr_node
