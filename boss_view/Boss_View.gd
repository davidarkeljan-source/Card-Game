class_name BossView
extends Control

const BASE_SIZE: Vector2 = Vector2(1920.0, 1080.0)

const DEBUG_HIT_RECT_COLORS: Array[Color] = [
	Color(0.18, 0.92, 0.45, 1.0),
	Color(1.0, 0.72, 0.16, 1.0),
	Color(0.28, 0.78, 1.0, 1.0),
	Color(1.0, 0.34, 0.62, 1.0),
	Color(0.76, 0.48, 1.0, 1.0)
]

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
		_refresh_debug_hit_rects()
@export var debug_hit_rects_key: Key = KEY_F3

var current_boss: BossDefinition = null
var current_config: BossSceneConfig = null
var current_state: BattleState = null
var current_mood_id: String = "CALM"
var is_dialogue_active: bool = false

# Логическая сцена 1920x1080 (cover-масштабирование) и её слои
var _scene_stage: Control
var _bg_rect: TextureRect
var _boss_rig: Control
var _boss_body_rect: TextureRect
var _boss_emotion_rect: TextureRect
var _table_fg: Control
var _table_tex_rect: TextureRect
var _table_tint_rect: ColorRect
var _props_layer: Control
var _lighting_layer: Control
var _room_darkness_rect: ColorRect
var _room_darkness_tex: TextureRect
var _ambient_light_rect: TextureRect
var _events_layer: Control
var _board_overlay: Control
var _hand_fan_root: Control
var _enemy_board_row: HBoxContainer
var _hp_badge: PanelContainer
var _hp_label: Label
var _debug_hit_rect_layer: Control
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

# Рантайм-состояние пропов, событий и дебага
var _prop_runtime: Dictionary = {}      # id -> {config, body, anim, light, hit_btn, state_id, frame_idx, frame_timer, flicker_phase, light_tween, base_light_alpha}
var _event_runtime: Dictionary = {}     # id -> {config, light, timer}
var _fan_cards: Array[Control] = []
var _darkness_tween: Tween = null
var _table_tween: Tween = null
var _table_base_tint: Color = Color(0.0, 0.0, 0.0, 0.0)
var _table_flash_alpha: float = 0.0
var _float_time: float = 0.0
var _debug_last_rects: Dictionary = {}
var _debug_last_mouse_pos: Vector2 = Vector2(-1.0, -1.0)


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


func _build_scene_layers() -> void:
	# Общий контейнер логической сцены 1920x1080 (cover-масштаб)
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

	# 3. Игровой стол (передний план)
	_table_fg = Control.new()
	_table_fg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_table_fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_table_fg)

	_table_tex_rect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	_table_fg.add_child(_table_tex_rect)

	_table_tint_rect = ColorRect.new()
	_table_tint_rect.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_table_tint_rect.offset_top = -340.0
	_table_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_table_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_fg.add_child(_table_tint_rect)

	# 4. Интерактивные и анимированные объекты (IGNORE, чтобы не перекрывать соседей; hit_btn имеет STOP)
	_props_layer = Control.new()
	_props_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_props_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_props_layer)

	# 5. Освещение комнаты и объектов (спрайтовое, без PointLight2D)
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

	# 6. Периодические события (молния)
	_events_layer = Control.new()
	_events_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_events_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_events_layer)

	# 7. Элементы боя на столе (IGNORE, чтобы клики проходили к _props_layer; кнопки карт имеют STOP)
	_board_overlay = Control.new()
	_board_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_board_overlay)

	_hand_fan_root = Control.new()
	_hand_fan_root.position = Vector2(960.0, 620.0)
	_hand_fan_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_overlay.add_child(_hand_fan_root)

	_enemy_board_row = HBoxContainer.new()
	_enemy_board_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemy_board_row.add_theme_constant_override("separation", 12)
	_enemy_board_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_overlay.add_child(_enemy_board_row)

	_hp_badge = PanelContainer.new()
	_hp_badge.custom_minimum_size = Vector2(96.0, 56.0)
	_hp_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.72, 0.14, 0.16, 0.96)
	hp_style.border_color = Color(0.95, 0.78, 0.34, 1.0)
	hp_style.set_border_width_all(3)
	hp_style.set_corner_radius_all(12)
	_hp_badge.add_theme_stylebox_override("panel", hp_style)
	_board_overlay.add_child(_hp_badge)

	_hp_label = Label.new()
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 28)
	_hp_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_badge.add_child(_hp_label)

	# Отключаемый debug-слой отрисовки hit_rect в координатах 1920x1080
	_debug_hit_rect_layer = Control.new()
	_debug_hit_rect_layer.name = "DebugHitRectLayer"
	_debug_hit_rect_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_debug_hit_rect_layer.z_index = 100
	_debug_hit_rect_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_hit_rect_layer.visible = debug_show_hit_rects
	_debug_hit_rect_layer.draw.connect(_on_debug_hit_rect_layer_draw)
	_scene_stage.add_child(_debug_hit_rect_layer)

	# Заглушка (прямой потомок BossView, вне масштабирования)
	_placeholder_label = Label.new()
	_placeholder_label.set_anchors_preset(Control.PRESET_CENTER)
	_placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_label.add_theme_font_size_override("font_size", 24)
	_placeholder_label.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_placeholder_label.visible = false
	_placeholder_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_placeholder_label)

	# 8. HUD на отдельном CanvasLayer (поверх света и молнии)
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

	# Попап осмотра карт (тоже вне затемнения/молнии)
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

	_refresh_debug_hit_rects()


func set_boss(boss: BossDefinition) -> void:
	current_boss = boss
	current_mood_id = "CALM"
	current_config = null
	if current_boss != null and current_boss.scene_config_path != "" and ResourceLoader.exists(current_boss.scene_config_path):
		current_config = load(current_boss.scene_config_path) as BossSceneConfig

	if title_label != null:
		if current_boss != null and current_boss.name_key != "":
			var hdr_fmt: String = tr("UI_BOSS_VIEW_HEADER")
			title_label.text = hdr_fmt % tr(current_boss.name_key) if hdr_fmt.contains("%s") else "%s — %s" % [tr("UI_BOSS_TITLE"), tr(current_boss.name_key)]
		else:
			title_label.text = tr("UI_BOSS_TITLE")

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
		_table_tex_rect.texture = null
		_boss_body_rect.texture = null
		_ambient_light_rect.texture = null
		_placeholder_label.text = tr("UI_BOSS_TITLE")
		_placeholder_label.visible = true
		if _ambient_player.playing:
			_ambient_player.stop()
		update_scene_layout()
		_refresh_debug_hit_rects()
		return

	_placeholder_label.visible = false
	_bg_rect.texture = current_config.background_texture
	_table_tex_rect.texture = current_config.table_texture
	_table_tex_rect.visible = current_config.table_texture != null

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
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = current_config.ambient_light_blend_mode
		_ambient_light_rect.material = mat
		_ambient_light_rect.modulate = Color(1.0, 1.0, 1.0, current_config.ambient_light_alpha)

	# Якоря элементов боя на столе
	_hand_fan_root.position = current_config.hand_anchor
	_enemy_board_row.position = Vector2(current_config.board_anchor.x - 560.0, current_config.board_anchor.y - 70.0)
	_enemy_board_row.custom_minimum_size = Vector2(1120.0, 140.0)
	_hp_badge.position = current_config.hp_badge_position - Vector2(48.0, 28.0)

	# Звук окружения (без наслаивания)
	if current_config.ambient_sound != null:
		if _ambient_player.stream != current_config.ambient_sound or not _ambient_player.playing:
			_ambient_player.stream = current_config.ambient_sound
			_ambient_player.volume_db = current_config.ambient_volume_db
			_ambient_player.play()
	else:
		_ambient_player.stop()

	# Создание интерактивных пропов
	for prop in current_config.props:
		if prop == null:
			continue
		_build_prop(prop)

	# Создание периодических событий
	for ev in current_config.periodic_events:
		if ev == null:
			continue
		_build_periodic_event(ev)

	update_scene_layout()
	_refresh_debug_hit_rects()


func _clear_dynamic_nodes() -> void:
	for c in _props_layer.get_children():
		c.queue_free()
	for c in _events_layer.get_children():
		c.queue_free()
	for key in _prop_runtime.keys():
		var data: Dictionary = _prop_runtime[key]
		var l: Node = data.get("light", null) as Node
		if l != null:
			l.queue_free()
	_prop_runtime.clear()
	_event_runtime.clear()
	_refresh_debug_hit_rects()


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
	_refresh_debug_hit_rects()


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

	# Свет объекта
	var light_rect: TextureRect = data["light"] as TextureRect
	if st.lighting_texture != null:
		light_rect.texture = st.lighting_texture
		light_rect.visible = true
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = st.lighting_blend_mode
		light_rect.material = mat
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

	# Темнота комнаты и программная подсветка стола
	if st.affects_room_darkness and current_config != null:
		var dark_a: float = clampf(st.darkness_alpha, 0.0, 1.0)
		var target_dark := Color(current_config.room_darkness_color.r, current_config.room_darkness_color.g, current_config.room_darkness_color.b, dark_a * current_config.room_darkness_color.a)
		var target_table: Color = current_config.table_dark_tint if dark_a > 0.25 else current_config.table_lit_tint
		_table_base_tint = target_table
		if instant:
			_room_darkness_rect.color = target_dark
			_room_darkness_tex.modulate.a = dark_a
			_update_table_tint()
		else:
			if _darkness_tween != null and _darkness_tween.is_valid():
				_darkness_tween.kill()
			_darkness_tween = create_tween().set_parallel(true)
			_darkness_tween.tween_property(_room_darkness_rect, "color", target_dark, st.transition_duration)
			_darkness_tween.tween_property(_room_darkness_tex, "modulate:a", dark_a, st.transition_duration)
			if _table_tween != null and _table_tween.is_valid():
				_table_tween.kill()
			_table_tween = create_tween()
			_table_tween.tween_method(func(c: Color) -> void:
				_table_base_tint = c
				_update_table_tint()
			, _table_tint_rect.color, target_table, st.transition_duration)


func _build_periodic_event(ev: PeriodicEventConfig) -> void:
	var light_rect: TextureRect = _make_fullscreen_tex_rect(Control.MOUSE_FILTER_IGNORE)
	light_rect.texture = ev.flash_texture
	light_rect.visible = ev.flash_texture != null
	light_rect.modulate = Color(ev.flash_modulate.r, ev.flash_modulate.g, ev.flash_modulate.b, 0.0)
	if ev.flash_texture != null:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = ev.flash_blend_mode
		light_rect.material = mat
	_events_layer.add_child(light_rect)

	_event_runtime[ev.id] = {
		"config": ev,
		"light": light_rect,
		"timer": randf_range(ev.min_interval_sec, maxf(ev.min_interval_sec, ev.max_interval_sec))
	}


func trigger_periodic_event(event_id: String) -> void:
	if not _event_runtime.has(event_id):
		return
	var data: Dictionary = _event_runtime[event_id]
	var ev: PeriodicEventConfig = data["config"] as PeriodicEventConfig
	var light_rect: TextureRect = data["light"] as TextureRect
	if light_rect.texture != null:
		var peak_a: float = ev.flash_modulate.a
		var tw := create_tween()
		tw.tween_property(light_rect, "modulate:a", peak_a, 0.06)
		tw.tween_property(light_rect, "modulate:a", peak_a * 0.15, 0.07)
		tw.tween_property(light_rect, "modulate:a", peak_a * 0.85, 0.05)
		tw.tween_property(light_rect, "modulate:a", 0.0, 0.42)

	var ft := create_tween()
	ft.tween_method(func(a: float) -> void:
		_table_flash_alpha = a
		_update_table_tint()
	, 0.0, ev.table_flash_strength, 0.06)
	ft.tween_method(func(a: float) -> void:
		_table_flash_alpha = a
		_update_table_tint()
	, ev.table_flash_strength, 0.0, 0.45)

	if not ev.sfx_variants.is_empty():
		var chosen: AudioStream = ev.sfx_variants[randi() % ev.sfx_variants.size()]
		if chosen != null:
			if ev.sfx_delay_sec > 0.0:
				await get_tree().create_timer(ev.sfx_delay_sec).timeout
			if is_inside_tree():
				_sfx_player.stream = chosen
				_sfx_player.play()


func _update_table_tint() -> void:
	if current_config == null:
		_table_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		return
	var flash_c: Color = current_config.table_flash_tint
	_table_tint_rect.color = _table_base_tint.lerp(Color(flash_c.r, flash_c.g, flash_c.b, maxf(_table_base_tint.a, flash_c.a)), clampf(_table_flash_alpha, 0.0, 1.0))


func _process(delta: float) -> void:
	_float_time += delta

	# Синхронизация debug-оверлея и живой правки hit_rect из Remote Inspector
	if _debug_hit_rect_layer != null:
		if _debug_hit_rect_layer.visible != debug_show_hit_rects:
			_debug_hit_rect_layer.visible = debug_show_hit_rects
			if debug_show_hit_rects:
				_debug_hit_rect_layer.queue_redraw()
		if debug_show_hit_rects:
			_sync_debug_hit_rects()
			var mpos: Vector2 = _debug_hit_rect_layer.get_local_mouse_position()
			if not mpos.is_equal_approx(_debug_last_mouse_pos):
				_debug_last_mouse_pos = mpos
				_debug_hit_rect_layer.queue_redraw()

	# Анимация кадров и мерцание света пропов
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

	# Периодические события (молния)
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

	# Лёгкое парение веера карт в «руке» босса
	for i in range(_fan_cards.size()):
		var c: Control = _fan_cards[i]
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


func _refresh_debug_hit_rects() -> void:
	_debug_last_rects.clear()
	if _debug_hit_rect_layer == null:
		return
	_debug_hit_rect_layer.visible = debug_show_hit_rects
	if debug_show_hit_rects:
		_sync_debug_hit_rects()
		_debug_hit_rect_layer.queue_redraw()


func _sync_debug_hit_rects() -> void:
	var changed: bool = false
	var seen_ids: Dictionary = {}
	for prop_id_var in _prop_runtime.keys():
		var prop_id: String = str(prop_id_var)
		var data: Dictionary = _prop_runtime[prop_id]
		var cfg: ScenePropConfig = data["config"] as ScenePropConfig
		if cfg == null or not cfg.is_interactive:
			continue
		seen_ids[prop_id] = true
		var hit_btn: Control = data.get("hit_btn", null) as Control
		if hit_btn != null:
			if not hit_btn.position.is_equal_approx(cfg.hit_rect.position):
				hit_btn.position = cfg.hit_rect.position
				changed = true
			if not hit_btn.size.is_equal_approx(cfg.hit_rect.size):
				hit_btn.size = cfg.hit_rect.size
				changed = true
		if not _debug_last_rects.has(prop_id) or (_debug_last_rects[prop_id] as Rect2) != cfg.hit_rect:
			_debug_last_rects[prop_id] = cfg.hit_rect
			changed = true
	if _debug_last_rects.size() != seen_ids.size():
		_debug_last_rects.clear()
		for k in seen_ids.keys():
			var d: Dictionary = _prop_runtime[k]
			var c: ScenePropConfig = d["config"] as ScenePropConfig
			if c != null:
				_debug_last_rects[k] = c.hit_rect
		changed = true
	if changed and _debug_hit_rect_layer != null:
		_debug_hit_rect_layer.queue_redraw()


func _on_debug_hit_rect_layer_draw() -> void:
	if not debug_show_hit_rects or _debug_hit_rect_layer == null:
		return
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 18
	var color_idx: int = 0
	for prop_id_var in _prop_runtime.keys():
		var prop_id: String = str(prop_id_var)
		var data: Dictionary = _prop_runtime[prop_id]
		var cfg: ScenePropConfig = data["config"] as ScenePropConfig
		if cfg == null or not cfg.is_interactive:
			continue
		var col: Color = DEBUG_HIT_RECT_COLORS[color_idx % DEBUG_HIT_RECT_COLORS.size()]
		color_idx += 1
		var r: Rect2 = cfg.hit_rect
		_debug_hit_rect_layer.draw_rect(r, Color(col.r, col.g, col.b, 0.20), true)
		_debug_hit_rect_layer.draw_rect(r, col, false, 3.0)
		var center: Vector2 = r.get_center()
		_debug_hit_rect_layer.draw_line(center + Vector2(-10.0, 0.0), center + Vector2(10.0, 0.0), col, 2.0)
		_debug_hit_rect_layer.draw_line(center + Vector2(0.0, -10.0), center + Vector2(0.0, 10.0), col, 2.0)
		if font != null:
			var label_txt: String = "%s (%d, %d, %dx%d)" % [cfg.id, roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]
			var sz: Vector2 = font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
			var bg_pos: Vector2 = Vector2(r.position.x, maxf(4.0, r.position.y - sz.y - 8.0))
			_debug_hit_rect_layer.draw_rect(Rect2(bg_pos - Vector2(4.0, 2.0), sz + Vector2(8.0, 6.0)), Color(0.0, 0.0, 0.0, 0.78), true)
			_debug_hit_rect_layer.draw_string(font, Vector2(bg_pos.x, bg_pos.y + font_size - 2.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, col)

	if font != null:
		var mpos: Vector2 = _debug_hit_rect_layer.get_local_mouse_position()
		if Rect2(Vector2.ZERO, BASE_SIZE).has_point(mpos):
			var c_txt: String = "x=%d y=%d" % [roundi(mpos.x), roundi(mpos.y)]
			var c_sz: Vector2 = font.get_string_size(c_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
			var draw_p: Vector2 = mpos + Vector2(16.0, 20.0)
			if draw_p.x + c_sz.x + 12.0 > BASE_SIZE.x:
				draw_p.x = mpos.x - c_sz.x - 16.0
			if draw_p.y + c_sz.y + 10.0 > BASE_SIZE.y:
				draw_p.y = mpos.y - c_sz.y - 12.0
			_debug_hit_rect_layer.draw_rect(Rect2(draw_p - Vector2(4.0, 2.0), c_sz + Vector2(8.0, 6.0)), Color(0.0, 0.0, 0.0, 0.80), true)
			_debug_hit_rect_layer.draw_string(font, Vector2(draw_p.x, draw_p.y + font_size - 2.0), c_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)


func refresh_stats(state: BattleState) -> void:
	current_state = state
	if state == null:
		return

	if _hp_label != null:
		_hp_label.text = str(state.enemy_hp)

	if stats_label != null:
		var fmt: String = tr("UI_BOSS_STATS")
		var count: int = fmt.count("%")
		if count == 5:
			stats_label.text = fmt % [state.enemy_hp, state.enemy_max_hp, state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()]
		elif count == 4:
			stats_label.text = fmt % [state.enemy_hp, state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()]
		else:
			stats_label.text = "%d | %d/%d | %d" % [state.enemy_hp, state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()]

	_rebuild_enemy_hand_fan(state.enemy_hand.size())
	_rebuild_enemy_board(state.enemy_board)


func _rebuild_enemy_hand_fan(card_count: int) -> void:
	for c in _hand_fan_root.get_children():
		c.queue_free()
	_fan_cards.clear()
	if card_count <= 0:
		return
	var center: float = float(card_count - 1) * 0.5
	for i in range(card_count):
		var t: float = (float(i) - center) / maxf(center, 1.0) if card_count > 1 else 0.0
		var card := PanelContainer.new()
		card.size = Vector2(68.0, 98.0)
		card.position = Vector2(t * minf(260.0, float(card_count) * 42.0) - 34.0, absf(t) * 18.0 - 49.0)
		card.pivot_offset = Vector2(34.0, 98.0)
		card.rotation = deg_to_rad(t * 14.0)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.22, 0.16, 0.30, 0.96)
		st.border_color = Color(0.84, 0.68, 0.34, 1.0)
		st.set_border_width_all(2)
		st.set_corner_radius_all(6)
		card.add_theme_stylebox_override("panel", st)
		_hand_fan_root.add_child(card)
		_fan_cards.append(card)


func _rebuild_enemy_board(board: Array[CardInstance]) -> void:
	for c in _enemy_board_row.get_children():
		c.queue_free()
	for unit in board:
		if unit == null or unit.creature_def == null:
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(132.0, 120.0)
		btn.text = "%s\n%d / %d" % [tr(unit.creature_def.name_key), unit.current_attack, unit.current_health]
		btn.add_theme_font_size_override("font_size", 14)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		var captured: CardInstance = unit
		btn.pressed.connect(func() -> void:
			_inspect_popup.show_card_instance(captured)
		)
		_enemy_board_row.add_child(btn)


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
			p.call("leave_all_characters", false)


func _make_fullscreen_tex_rect(mf: Control.MouseFilter) -> TextureRect:
	var tr_node := TextureRect.new()
	tr_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr_node.mouse_filter = mf
	return tr_node
