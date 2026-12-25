class_name BossView
extends Control

const BASE_SIZE: Vector2 = Vector2(1920.0, 1080.0)
const TABLE_SHADER_PATH: String = "res://boss_view/table_perspective.gdshader"

const DEFAULT_QUAD_TL: Vector2 = Vector2(0.145, 0.590)
const DEFAULT_QUAD_TR: Vector2 = Vector2(0.855, 0.590)
const DEFAULT_QUAD_BR: Vector2 = Vector2(0.985, 0.995)
const DEFAULT_QUAD_BL: Vector2 = Vector2(0.015, 0.995)

const OPEN_QUAD_TL: Vector2 = Vector2(0.030, 0.440)
const OPEN_QUAD_TR: Vector2 = Vector2(0.970, 0.440)
const OPEN_QUAD_BR: Vector2 = Vector2(1.000, 1.000)
const OPEN_QUAD_BL: Vector2 = Vector2(0.000, 1.000)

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
var table_morph: float = 1.0:
	set(value):
		var clamped: float = clampf(value, 0.0, 1.0)
		if is_equal_approx(table_morph, clamped):
			return
		table_morph = clamped
		_projection_dirty = true
		if is_node_ready() and visible:
			sync_table_projection()

var _board_view_ref: BoardView = null
var _board_texture_ref: Texture2D = null

# Логическая сцена 1920x1080 (cover-масштабирование) и её слои
var _scene_stage: Control
var _bg_rect: TextureRect
var _boss_rig: Control
var _boss_body_rect: TextureRect
var _boss_emotion_rect: TextureRect
var _table_perspective_rect: TextureRect
var _table_shader_mat: ShaderMaterial = null
var _props_layer: Control
var _lighting_layer: Control
var _room_darkness_rect: ColorRect
var _room_darkness_tex: TextureRect
var _ambient_light_rect: TextureRect
var _events_layer: Control
var _board_overlay: Control
var _hand_fan_root: Control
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

# Рантайм-состояние пропов, событий, проекции стола и дебага
var _prop_runtime: Dictionary = {}
var _event_runtime: Dictionary = {}
var _fan_cards: Array[Control] = []
var _darkness_tween: Tween = null
var _table_tween: Tween = null
var _table_base_tint: Color = Color(0.0, 0.0, 0.0, 0.0)
var _table_current_tint: Color = Color(0.0, 0.0, 0.0, 0.0)
var _table_flash_alpha: float = 0.0
var _inv_r0: Vector3 = Vector3(1.0, 0.0, 0.0)
var _inv_r1: Vector3 = Vector3(0.0, 1.0, 0.0)
var _inv_r2: Vector3 = Vector3(0.0, 0.0, 1.0)
var _crop_rect: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
var _last_quad_points: Array[Vector2] = [DEFAULT_QUAD_TL, DEFAULT_QUAD_TR, DEFAULT_QUAD_BR, DEFAULT_QUAD_BL]
var _float_time: float = 0.0
var _blend_material_cache: Dictionary = {}
var _projection_dirty: bool = true
var _last_capture_rect: Rect2 = Rect2()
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
		_projection_dirty = true
		sync_table_projection()


func set_board_source(p_board_view: BoardView, p_texture: Texture2D) -> void:
	_board_view_ref = p_board_view
	_board_texture_ref = p_texture
	if _table_perspective_rect != null:
		_table_perspective_rect.texture = p_texture
		_table_perspective_rect.visible = p_texture != null
	_projection_dirty = true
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
	if _table_perspective_rect == null or _table_shader_mat == null:
		return

	var target_tl: Vector2 = current_config.table_quad_tl if current_config != null else DEFAULT_QUAD_TL
	var target_tr: Vector2 = current_config.table_quad_tr if current_config != null else DEFAULT_QUAD_TR
	var target_br: Vector2 = current_config.table_quad_br if current_config != null else DEFAULT_QUAD_BR
	var target_bl: Vector2 = current_config.table_quad_bl if current_config != null else DEFAULT_QUAD_BL

	var p0: Vector2 = OPEN_QUAD_TL.lerp(target_tl, table_morph)
	var p1: Vector2 = OPEN_QUAD_TR.lerp(target_tr, table_morph)
	var p2: Vector2 = OPEN_QUAD_BR.lerp(target_br, table_morph)
	var p3: Vector2 = OPEN_QUAD_BL.lerp(target_bl, table_morph)
	_last_quad_points = [p0, p1, p2, p3]

	_compute_inverse_homography(p0, p1, p2, p3)
	_table_shader_mat.set_shader_parameter("inv_r0", _inv_r0)
	_table_shader_mat.set_shader_parameter("inv_r1", _inv_r1)
	_table_shader_mat.set_shader_parameter("inv_r2", _inv_r2)

	if _board_view_ref != null and _board_view_ref.size.x > 1.0 and _board_view_ref.size.y > 1.0:
		var cap: Rect2 = _board_view_ref.get_table_capture_rect()
		_last_capture_rect = cap
		var bv_sz: Vector2 = _board_view_ref.size
		var x0: float = clampf(cap.position.x / bv_sz.x, 0.0, 1.0)
		var y0: float = clampf(cap.position.y / bv_sz.y, 0.0, 1.0)
		var x1: float = clampf(cap.end.x / bv_sz.x, x0 + 0.01, 1.0)
		var y1: float = clampf(cap.end.y / bv_sz.y, y0 + 0.01, 1.0)
		_crop_rect = Rect2(x0, y0, x1 - x0, y1 - y0)
	else:
		_last_capture_rect = Rect2()
		_crop_rect = Rect2(0.0, 0.0, 1.0, 1.0)

	_table_shader_mat.set_shader_parameter("crop_rect", Vector4(_crop_rect.position.x, _crop_rect.position.y, _crop_rect.size.x, _crop_rect.size.y))
	_table_shader_mat.set_shader_parameter("table_tint", _table_current_tint)
	_projection_dirty = false
	if debug_show_hit_rects and _debug_hit_rect_layer != null:
		_debug_hit_rect_layer.queue_redraw()


func _compute_inverse_homography(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> void:
	var dx1: float = p1.x - p2.x
	var dy1: float = p1.y - p2.y
	var dx2: float = p3.x - p2.x
	var dy2: float = p3.y - p2.y
	var sx: float = p0.x - p1.x + p2.x - p3.x
	var sy: float = p0.y - p1.y + p2.y - p3.y
	var denom: float = dx1 * dy2 - dx2 * dy1
	if absf(denom) < 0.000001:
		_inv_r0 = Vector3(1.0, 0.0, 0.0)
		_inv_r1 = Vector3(0.0, 1.0, 0.0)
		_inv_r2 = Vector3(0.0, 0.0, 1.0)
		return

	var g: float = (sx * dy2 - dx2 * sy) / denom
	var h: float = (dx1 * sy - sx * dy1) / denom
	var a: float = p1.x - p0.x + g * p1.x
	var b: float = p3.x - p0.x + h * p3.x
	var c: float = p0.x
	var d: float = p1.y - p0.y + g * p1.y
	var e: float = p3.y - p0.y + h * p3.y
	var f: float = p0.y

	_inv_r0 = Vector3(e - f * h, c * h - b, b * f - c * e)
	_inv_r1 = Vector3(f * g - d, a - c * g, c * d - a * f)
	_inv_r2 = Vector3(d * h - e * g, b * g - a * h, a * e - b * d)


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
	if ResourceLoader.exists(TABLE_SHADER_PATH):
		var sh: Shader = load(TABLE_SHADER_PATH) as Shader
		if sh != null:
			_table_shader_mat = ShaderMaterial.new()
			_table_shader_mat.shader = sh
			_table_perspective_rect.material = _table_shader_mat
	_table_perspective_rect.texture = _board_texture_ref
	_table_perspective_rect.visible = _board_texture_ref != null
	_table_perspective_rect.gui_input.connect(_on_table_gui_input)
	_scene_stage.add_child(_table_perspective_rect)

	# 6. Интерактивные и анимированные пропы (поверх стола, чтобы свеча не обрезалась и кликалась первой)
	_props_layer = Control.new()
	_props_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_props_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_props_layer)

	# 7. Парящий веер карт в «руке» босса (старые дубли _enemy_board_row и _hp_badge удалены)
	_board_overlay = Control.new()
	_board_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_stage.add_child(_board_overlay)

	_hand_fan_root = Control.new()
	_hand_fan_root.position = Vector2(960.0, 560.0)
	_hand_fan_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_overlay.add_child(_hand_fan_root)

	# Отключаемый debug-слой (F3): hit_rect пропов + 4 угла трапеции стола
	_debug_hit_rect_layer = Control.new()
	_debug_hit_rect_layer.name = "DebugHitRectLayer"
	_debug_hit_rect_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_debug_hit_rect_layer.z_index = 100
	_debug_hit_rect_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_hit_rect_layer.visible = debug_show_hit_rects
	_debug_hit_rect_layer.draw.connect(_on_debug_hit_rect_layer_draw)
	_scene_stage.add_child(_debug_hit_rect_layer)

	# Заглушка (если конфиг сцены не задан)
	_placeholder_label = Label.new()
	_placeholder_label.set_anchors_preset(Control.PRESET_CENTER)
	_placeholder_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_label.add_theme_font_size_override("font_size", 24)
	_placeholder_label.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_placeholder_label.visible = false
	_placeholder_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_placeholder_label)

	# 8. Верхний HUD на отдельном CanvasLayer (без старого ХП в строке stats_label)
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
	_refresh_debug_hit_rects()


func _on_table_gui_input(event: InputEvent) -> void:
	if is_dialogue_active or Dialogic.current_timeline != null:
		return
	if _board_view_ref == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return

	var uv := Vector2(
		mb.position.x / maxf(1.0, _table_perspective_rect.size.x),
		mb.position.y / maxf(1.0, _table_perspective_rect.size.y)
	)
	var p := Vector3(uv.x, uv.y, 1.0)
	var qz: float = _inv_r2.dot(p)
	if absf(qz) < 0.0001:
		return
	var q := Vector2(_inv_r0.dot(p) / qz, _inv_r1.dot(p) / qz)
	if q.x < 0.0 or q.x > 1.0 or q.y < 0.0 or q.y > 1.0:
		return

	var board_uv: Vector2 = _crop_rect.position + q * _crop_rect.size
	var board_pt: Vector2 = board_uv * _board_view_ref.size
	var unit: CardInstance = _board_view_ref.get_unit_at_local_point(board_pt)
	if unit != null:
		_inspect_popup.show_card_instance(unit)
		_table_perspective_rect.accept_event()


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
		_boss_body_rect.texture = null
		_ambient_light_rect.texture = null
		_placeholder_label.text = tr("UI_BOSS_TITLE")
		_placeholder_label.visible = true
		if _ambient_player.playing:
			_ambient_player.stop()
		update_scene_layout()
		_projection_dirty = true
		sync_table_projection()
		_refresh_debug_hit_rects()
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
	_projection_dirty = true
	sync_table_projection()
	_refresh_debug_hit_rects()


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
	_table_flash_alpha = 0.0
	_update_table_tint()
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
			, _table_current_tint, target_table, st.transition_duration)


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
	ft.tween_method(func(a: float) -> void:
		_table_flash_alpha = a
		_update_table_tint()
	, _table_flash_alpha, ev.table_flash_strength, 0.06)
	ft.tween_method(func(a: float) -> void:
		_table_flash_alpha = a
		_update_table_tint()
	, ev.table_flash_strength, 0.0, 0.45)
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


func _update_table_tint() -> void:
	if current_config == null:
		_table_current_tint = Color(0.0, 0.0, 0.0, 0.0)
	else:
		var flash_c: Color = current_config.table_flash_tint
		_table_current_tint = _table_base_tint.lerp(
			Color(flash_c.r, flash_c.g, flash_c.b, maxf(_table_base_tint.a, flash_c.a)),
			clampf(_table_flash_alpha, 0.0, 1.0)
		)
	if _table_shader_mat != null:
		_table_shader_mat.set_shader_parameter("table_tint", _table_current_tint)


func _process(delta: float) -> void:
	_float_time += delta

	if visible:
		if not _projection_dirty and _board_view_ref != null and _board_view_ref.size.x > 1.0 and _board_view_ref.size.y > 1.0:
			if _board_view_ref.get_table_capture_rect() != _last_capture_rect:
				_projection_dirty = true
		if _projection_dirty:
			sync_table_projection()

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

	if visible:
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

	# Контур 4 углов трапеции стола в координатах 1920x1080
	if _last_quad_points.size() == 4:
		var q_col := Color(0.20, 0.90, 1.0, 0.95)
		var labels: Array[String] = ["TL", "TR", "BR", "BL"]
		for i in range(4):
			var a: Vector2 = _last_quad_points[i] * BASE_SIZE
			var b: Vector2 = _last_quad_points[(i + 1) % 4] * BASE_SIZE
			_debug_hit_rect_layer.draw_line(a, b, q_col, 3.0)
			_debug_hit_rect_layer.draw_circle(a, 7.0, q_col)
			if font != null:
				var q_txt: String = "%s (%.3f, %.3f)" % [labels[i], _last_quad_points[i].x, _last_quad_points[i].y]
				var pos: Vector2 = a + Vector2(10.0, -10.0 if i < 2 else -18.0)
				_debug_hit_rect_layer.draw_string(font, pos, q_txt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, q_col)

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

	if stats_label != null:
		var fmt_short: String = tr("UI_BOSS_STATS_SHORT")
		if fmt_short != "UI_BOSS_STATS_SHORT" and fmt_short.count("%") == 3:
			stats_label.text = fmt_short % [state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()]
		else:
			stats_label.text = "%d/%d | %d" % [state.enemy_mana, state.enemy_max_mana, state.enemy_hand.size()]

	_rebuild_enemy_hand_fan(state.enemy_hand.size())
	_projection_dirty = true
	if visible:
		sync_table_projection()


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
	_projection_dirty = true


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
